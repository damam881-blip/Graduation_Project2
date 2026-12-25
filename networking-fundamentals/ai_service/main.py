"""Local AI tutor HTTP service.

N5-03: typed internal request/response around the approved-content retrieval
adapter. There is no external or hosted inference. The current adapter is a
deterministic extractive retrieval engine (`grounded-retrieval-v1`) over the
validated v004 snapshot; it never falls back to v003 or to unapproved content.
"""

from __future__ import annotations

import os
from pathlib import Path
from typing import Literal

from fastapi import FastAPI, Header, HTTPException
from fastapi.responses import JSONResponse
from pydantic import BaseModel, Field

from snapshot import (
    MODEL_NAME,
    REQUIRED_CONTENT_VERSION,
    STATE_INVALID,
    STATE_MISSING,
    STATE_VERIFIED,
    SnapshotValidationError,
)
from tutor import KnowledgeBase, load_sections

SERVICE_ROOT = Path(__file__).resolve().parent
DEFAULT_CONTENT_FILE = ".local/ai-sections-v004.json"
DEFAULT_INTERNAL_TOKEN = "local-dev-internal-token"


def resolve_config() -> tuple[str, Path, str]:
    """Resolves the required version, snapshot path and internal token."""
    required_version = (
        os.environ.get("AI_REQUIRED_CONTENT_VERSION", REQUIRED_CONTENT_VERSION)
        or REQUIRED_CONTENT_VERSION
    )
    raw_content_file = os.environ.get("AI_CONTENT_FILE", DEFAULT_CONTENT_FILE)
    content_file = Path(raw_content_file)
    if not content_file.is_absolute():
        content_file = SERVICE_ROOT / content_file
    internal_token = (
        os.environ.get("AI_INTERNAL_TOKEN", DEFAULT_INTERNAL_TOKEN)
        or DEFAULT_INTERNAL_TOKEN
    )
    return required_version, content_file, internal_token


class HistoryMessage(BaseModel):
    role: Literal["user", "assistant"]
    content: str = Field(min_length=1, max_length=2000)


class ChatRequest(BaseModel):
    question: str = Field(min_length=1, max_length=1000)
    language: Literal["en", "ar"] = "en"
    mode: Literal["general", "course"] = "general"
    courseId: str | None = Field(default=None, pattern=r"^course-\d{2}$")
    lessonId: str | None = Field(default=None, pattern=r"^lesson-\d{2}-\d{2}$")
    contentVersion: str | None = Field(default=None, pattern=r"^v\d{3}$")
    history: list[HistoryMessage] = Field(default_factory=list, max_length=10)


class CitationResponse(BaseModel):
    sourceId: str
    courseId: str
    lessonId: str
    sectionId: str
    lessonTitle: str
    courseTitle: str


class ChatResponse(BaseModel):
    answer: str
    language: Literal["en", "ar"]
    mode: Literal["general", "course"]
    contentVersion: str
    grounded: bool
    citations: list[CitationResponse]
    model: str


def _load_knowledge_base(
    required_version: str,
    content_file: Path,
) -> tuple[KnowledgeBase | None, str | None, dict[str, object]]:
    meta: dict[str, object] = {
        "contentVersion": None,
        "snapshotChecksum": None,
        "snapshotValidation": STATE_MISSING,
        "sectionCount": 0,
    }
    try:
        document, sections = load_sections(content_file, required_version)
        if not sections:
            meta["snapshotValidation"] = STATE_INVALID
            return None, "No approved content sections were found.", meta
        knowledge_base = KnowledgeBase(
            document.content_version,
            sections,
            snapshot_checksum=document.snapshot_checksum,
        )
        meta = {
            "contentVersion": document.content_version,
            "snapshotChecksum": document.snapshot_checksum,
            "snapshotValidation": document.validation_status,
            "sectionCount": document.section_count,
        }
        return knowledge_base, None, meta
    except SnapshotValidationError as error:
        meta = {
            "contentVersion": error.content_version,
            "snapshotChecksum": error.snapshot_checksum,
            "snapshotValidation": error.validation_status,
            "sectionCount": 0,
        }
        return None, str(error), meta
    except Exception as error:  # noqa: BLE001 - report readiness failure
        meta["snapshotValidation"] = STATE_INVALID
        return None, f"Knowledge base unavailable: {type(error).__name__}", meta


def create_app(
    knowledge_base: KnowledgeBase | None = None,
    load_error: str | None = None,
    internal_token: str | None = None,
    *,
    required_version: str | None = None,
    content_file: str | Path | None = None,
    load_meta: dict[str, object] | None = None,
) -> FastAPI:
    """Builds the app; tests inject a preloaded knowledge base/token."""
    env_required, env_content_file, env_token = resolve_config()
    resolved_required = required_version or env_required
    resolved_content_file = (
        Path(content_file)
        if content_file is not None
        else env_content_file
    )
    expected_token = internal_token or env_token

    if knowledge_base is None and load_error is None:
        knowledge_base, load_error, meta = _load_knowledge_base(
            resolved_required, resolved_content_file
        )
    elif knowledge_base is not None:
        loaded_version = knowledge_base.version
        validation = (
            STATE_VERIFIED
            if loaded_version == resolved_required
            else "version_mismatch"
        )
        meta = {
            "contentVersion": loaded_version,
            "snapshotChecksum": knowledge_base.snapshot_checksum or None,
            "snapshotValidation": validation,
            "sectionCount": knowledge_base.snapshot_section_count,
        }
        if loaded_version != resolved_required:
            load_error = load_error or (
                f"Loaded content {loaded_version} does not match required "
                f"{resolved_required}."
            )
    else:
        meta = {
            "contentVersion": None,
            "snapshotChecksum": None,
            "snapshotValidation": STATE_INVALID,
            "sectionCount": 0,
        }
        if load_meta is not None:
            meta.update(load_meta)

    if load_error is None and knowledge_base is not None:
        if knowledge_base.version != resolved_required:
            load_error = (
                f"Loaded content {knowledge_base.version} does not match "
                f"required {resolved_required}."
            )
            meta["snapshotValidation"] = "version_mismatch"
        elif meta.get("snapshotValidation") != STATE_VERIFIED:
            load_error = load_error or "The content snapshot is not verified."

    is_ready = (
        knowledge_base is not None
        and load_error is None
        and knowledge_base.version == resolved_required
        and meta.get("snapshotValidation") == STATE_VERIFIED
    )

    application = FastAPI(title="Networking AI Service", version="1.2.0")

    def health_payload(status_value: str) -> dict[str, object]:
        loaded_version = (
            knowledge_base.version
            if knowledge_base is not None
            else meta.get("contentVersion")
        )
        snapshot_checksum = (
            knowledge_base.snapshot_checksum
            if knowledge_base is not None and knowledge_base.snapshot_checksum
            else meta.get("snapshotChecksum")
        )
        section_count = (
            knowledge_base.snapshot_section_count
            if knowledge_base is not None
            else int(meta.get("sectionCount") or 0)
        )
        # Prefer the loaded snapshot's declared section count when known;
        # for an injected mismatch the validated/derived count is shown.
        if knowledge_base is not None and knowledge_base.version == resolved_required:
            section_count = int(meta.get("sectionCount") or section_count)
        return {
            "status": status_value,
            "service": "networking-ai",
            "model": MODEL_NAME,
            "requiredContentVersion": resolved_required,
            "contentVersion": loaded_version,
            "loadedContentVersion": loaded_version,
            "sectionCount": section_count,
            "snapshotChecksum": snapshot_checksum,
            "snapshotValidation": meta.get("snapshotValidation", STATE_INVALID),
            "ready": is_ready,
        }

    @application.get("/health/live")
    def health_live() -> dict[str, object]:
        # Liveness answers as long as the process is serving; the snapshot
        # fields show whether the required v004 snapshot is loaded and valid.
        return health_payload("ok")

    @application.get("/health/ready")
    def health_ready():
        if not is_ready:
            payload = health_payload("not_ready")
            message = load_error or "The required content snapshot is not ready."
            payload["error"] = {"code": "UNAVAILABLE", "message": message}
            payload["detail"] = {"code": "UNAVAILABLE", "message": message}
            return JSONResponse(status_code=503, content=payload)
        return health_payload("ok")

    @application.post("/v1/chat", response_model=ChatResponse)
    def chat(
        request: ChatRequest,
        x_internal_token: str | None = Header(default=None, alias="X-Internal-Token"),
    ) -> ChatResponse:
        if x_internal_token != expected_token:
            raise HTTPException(
                status_code=401,
                detail={"code": "UNAUTHORIZED", "message": "Invalid internal token."},
            )
        if knowledge_base is None or not is_ready:
            raise HTTPException(
                status_code=503,
                detail={
                    "code": "UNAVAILABLE",
                    "message": load_error or "Unavailable.",
                },
            )
        if (
            request.contentVersion is not None
            and request.contentVersion != knowledge_base.version
        ):
            raise HTTPException(
                status_code=409,
                detail={
                    "code": "CONTENT_VERSION_MISMATCH",
                    "message": "The requested content version is not loaded.",
                    "currentContentVersion": knowledge_base.version,
                },
            )

        question = request.question.strip()
        if not question:
            raise HTTPException(
                status_code=422,
                detail={"code": "INVALID_REQUEST", "message": "Question is empty."},
            )

        answer = knowledge_base.answer(
            question=question,
            language=request.language,
            mode=request.mode,
            course_id=request.courseId,
            lesson_id=request.lessonId,
        )
        return ChatResponse(
            answer=answer.text,
            language=answer.language,
            mode=answer.mode,
            contentVersion=answer.content_version,
            grounded=answer.grounded,
            citations=[
                CitationResponse(**citation.as_dict())
                for citation in answer.citations
            ],
            model=answer.model,
        )

    return application


app = create_app()
