"""Local AI tutor HTTP service.

N5-03: typed internal request/response around the approved-content retrieval
adapter. There is no external or hosted inference. The current adapter is a
deterministic extractive retrieval engine (`grounded-retrieval-v1`); a local
open-weight model adapter can be added behind the same contract once model
weights and a CPU runtime are available.
"""

from __future__ import annotations

import os
from pathlib import Path
from typing import Literal

from fastapi import FastAPI, Header, HTTPException
from pydantic import BaseModel, Field

from tutor import KnowledgeBase, load_sections

DEFAULT_CONTENT_ROOT = Path(__file__).resolve().parent.parent / "backend" / "content"
DEFAULT_INTERNAL_TOKEN = "local-dev-internal-token"

_INTERNAL_TOKEN = os.environ.get("AI_INTERNAL_TOKEN", DEFAULT_INTERNAL_TOKEN)
_CONTENT_ROOT = Path(os.environ.get("AI_CONTENT_ROOT", str(DEFAULT_CONTENT_ROOT)))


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


def _load_knowledge_base() -> tuple[KnowledgeBase | None, str | None]:
    try:
        version, sections = load_sections(_CONTENT_ROOT)
        if not sections:
            return None, "No approved content sections were found."
        return KnowledgeBase(version, sections), None
    except Exception as error:  # noqa: BLE001 - report readiness failure
        return None, f"Knowledge base unavailable: {type(error).__name__}"


def create_app(
    knowledge_base: KnowledgeBase | None = None,
    load_error: str | None = None,
    internal_token: str | None = None,
) -> FastAPI:
    """Builds the app; tests inject a preloaded knowledge base/token."""
    if knowledge_base is None and load_error is None:
        knowledge_base, load_error = _load_knowledge_base()
    expected_token = internal_token or _INTERNAL_TOKEN

    application = FastAPI(title="Networking AI Service", version="1.1.0")

    @application.get("/health/live")
    def health_live() -> dict[str, str]:
        return {"status": "ok", "service": "networking-ai"}

    @application.get("/health/ready")
    def health_ready() -> dict[str, object]:
        if knowledge_base is None:
            raise HTTPException(
                status_code=503,
                detail={"code": "UNAVAILABLE", "message": load_error},
            )
        return {
            "status": "ok",
            "service": "networking-ai",
            "model": "grounded-retrieval-v1",
            "contentVersion": knowledge_base.version,
            "sectionCount": knowledge_base.section_count,
        }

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
        if knowledge_base is None:
            raise HTTPException(
                status_code=503,
                detail={"code": "UNAVAILABLE", "message": load_error or "Unavailable."},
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
