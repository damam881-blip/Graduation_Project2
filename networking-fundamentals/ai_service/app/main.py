from __future__ import annotations

import asyncio
import secrets
import threading
from pathlib import Path

from fastapi import Depends, FastAPI, Header, HTTPException, Request, status

from app.providers.base import ModelProvider, ModelTimedOut, ModelUnavailable
from app.n5_04 import (
    SharedKnowledgeRetriever,
    UnifiedAnswerPreviewRequest,
    UnifiedTutorOrchestrator,
)
from app.providers.llama_cpp import LlamaCppLocalProvider
from app.providers.unavailable import DisabledProvider
from app.schemas import GenerateDraftRequest, GenerateDraftResponse, TokenUsage
from app.service import generate_draft
from app.settings import Settings


def create_provider(settings: Settings) -> ModelProvider:
    if settings.provider == "llama_cpp":
        return LlamaCppLocalProvider(
            base_url=settings.llama_cpp_base_url,
            model_name=settings.local_model_name,
            timeout_seconds=settings.request_timeout_seconds,
        )
    return DisabledProvider()


def create_app(settings: Settings | None = None,
               provider: ModelProvider | None = None) -> FastAPI:
    cfg = settings or Settings.from_env()
    cfg.validate()
    model_provider = provider or create_provider(cfg)
    generation_slots = asyncio.Semaphore(cfg.max_concurrent_generations)

    app = FastAPI(
        title="Networking AI Service",
        version="0.4.0-dev",
        description="Private local inference adapter with an opt-in, non-student N5-04 preview endpoint.",
    )
    # Attach dependencies at construction time so tests and ASGI hosts that do not
    # manage lifespan events still have a fully initialized app.
    app.state.settings = cfg
    app.state.model_provider = model_provider
    app.state.generation_slots = generation_slots
    app.state.unified_tutor_orchestrator = None
    app.state.preview_orchestrator_lock = threading.Lock()

    @app.get("/health/live")
    async def health_live():
        # Preserve the existing N5-00 liveness contract exactly.
        return {"status": "ok", "service": "networking-ai"}

    @app.get("/health/ready")
    async def health_ready():
        configured = bool(cfg.generation_enabled and cfg.internal_token and cfg.provider != "disabled")
        if not configured:
            return {"status": "not_ready", "generationEnabled": False}
        is_ready = await model_provider.ready()
        return {
            "status": "ready" if is_ready else "not_ready",
            "generationEnabled": True,
            "provider": cfg.provider,
        }

    async def require_internal_token(
        x_ai_internal_token: str | None = Header(default=None, alias="X-AI-Internal-Token")
    ) -> None:
        if not cfg.internal_token:
            raise HTTPException(
                status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
                detail={"code": "internal_auth_not_configured", "message": "Internal authentication is not configured"},
            )
        if not x_ai_internal_token or not secrets.compare_digest(
            x_ai_internal_token, cfg.internal_token
        ):
            raise HTTPException(
                status_code=status.HTTP_401_UNAUTHORIZED,
                detail={"code": "invalid_internal_caller", "message": "Internal caller authentication failed"},
            )

    @app.post(
        "/internal/v1/generate-draft",
        response_model=GenerateDraftResponse,
        dependencies=[Depends(require_internal_token)],
    )
    async def generate_draft_endpoint(payload: GenerateDraftRequest, request: Request):
        if not cfg.generation_enabled:
            raise HTTPException(
                status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
                detail={"code": "generation_disabled", "message": "Local generation is disabled"},
            )
        if cfg.provider == "disabled":
            raise HTTPException(
                status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
                detail={"code": "model_not_configured", "message": "No local model is configured"},
            )
        if (
            payload.knowledge_base_release_id != cfg.pinned_kb_release_id
            or any(item.release_id != cfg.pinned_kb_release_id for item in payload.evidence)
        ):
            raise HTTPException(
                status_code=status.HTTP_409_CONFLICT,
                detail={"code": "kb_release_mismatch", "message": "Request/evidence does not use the pinned knowledge-base release"},
            )
        evidence_chars = sum(len(item.heading) + len(item.body) for item in payload.evidence)
        if len(payload.question) > cfg.max_question_chars:
            raise HTTPException(status_code=413, detail={"code": "question_too_large"})
        if len(payload.evidence) > cfg.max_evidence_items or evidence_chars > cfg.max_evidence_chars:
            raise HTTPException(status_code=413, detail={"code": "evidence_too_large"})

        slots: asyncio.Semaphore = request.app.state.generation_slots
        try:
            await asyncio.wait_for(slots.acquire(), timeout=0.05)
        except TimeoutError as exc:
            raise HTTPException(
                status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
                detail={"code": "generation_busy", "message": "Local inference capacity is busy"},
                headers={"Retry-After": "2"},
            ) from exc

        try:
            result = await asyncio.wait_for(
                generate_draft(
                    request.app.state.model_provider,
                    payload,
                    max_tokens=cfg.max_output_tokens,
                    temperature=cfg.temperature,
                ),
                timeout=cfg.request_timeout_seconds,
            )
        except (TimeoutError, ModelTimedOut) as exc:
            raise HTTPException(
                status_code=status.HTTP_504_GATEWAY_TIMEOUT,
                detail={"code": "local_model_timeout", "message": "Local model response timed out"},
            ) from exc
        except ModelUnavailable as exc:
            raise HTTPException(
                status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
                detail={"code": "local_model_unavailable", "message": str(exc)},
            ) from exc
        finally:
            slots.release()

        if not result.text.strip():
            raise HTTPException(
                status_code=status.HTTP_502_BAD_GATEWAY,
                detail={"code": "empty_model_output", "message": "Local model returned an empty draft"},
            )

        return GenerateDraftResponse(
            draftAnswer=result.text,
            language=payload.language,
            contentVersion=payload.content_version,
            knowledgeBaseReleaseId=payload.knowledge_base_release_id,
            model=result.model,
            finishReason=result.finish_reason,
            usage=TokenUsage(
                promptTokens=result.prompt_tokens,
                completionTokens=result.completion_tokens,
                totalTokens=result.total_tokens,
            ) if any(v is not None for v in (
                result.prompt_tokens, result.completion_tokens, result.total_tokens
            )) else None,
            finalizationRequired=True,
            groundingStatus="not_validated",
        )

    def get_preview_orchestrator() -> UnifiedTutorOrchestrator:
        # Guard lazy initialization so concurrent first requests do not build
        # duplicate BM25 indexes or race while loading the frozen release.
        with app.state.preview_orchestrator_lock:
            existing = app.state.unified_tutor_orchestrator
            if existing is not None:
                return existing

            release_path = Path(cfg.knowledge_base_release_dir)
            if not release_path.is_absolute():
                project_root = Path(__file__).resolve().parents[1]
                release_path = project_root / release_path

            retriever = SharedKnowledgeRetriever(release_path)
            if retriever.release_id != cfg.pinned_kb_release_id:
                raise HTTPException(
                    status_code=status.HTTP_409_CONFLICT,
                    detail={
                        "code": "kb_release_mismatch",
                        "message": "Loaded knowledge-base release does not match the pinned release",
                    },
                )

            orchestrator = UnifiedTutorOrchestrator(
                retriever,
                model_provider,
                max_tokens=cfg.max_output_tokens,
                temperature=cfg.temperature,
                top_k=cfg.preview_top_k,
            )
            app.state.unified_tutor_orchestrator = orchestrator
            return orchestrator

    # This endpoint is private development preview only. It is not a student API.
    @app.post(
        "/internal/v1/preview-answer",
        dependencies=[Depends(require_internal_token)],
    )
    async def preview_answer_endpoint(payload: UnifiedAnswerPreviewRequest, request: Request):
        if not cfg.preview_endpoint_enabled:
            raise HTTPException(
                status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
                detail={"code": "preview_endpoint_disabled", "message": "Internal preview endpoint is disabled"},
            )
        if not cfg.generation_enabled:
            raise HTTPException(
                status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
                detail={"code": "generation_disabled", "message": "Local generation is disabled"},
            )
        if not cfg.allow_unapproved_gate_preview:
            raise HTTPException(
                status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
                detail={
                    "code": "development_gate_preview_not_enabled",
                    "message": "The provisional evidence gate has not passed independent acceptance",
                },
            )
        if cfg.provider == "disabled":
            raise HTTPException(
                status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
                detail={"code": "model_not_configured", "message": "No local model is configured"},
            )
        if payload.knowledge_base_release_id != cfg.pinned_kb_release_id:
            raise HTTPException(
                status_code=status.HTTP_409_CONFLICT,
                detail={"code": "kb_release_mismatch", "message": "Request does not use the pinned knowledge-base release"},
            )
        if len(payload.question) > cfg.max_question_chars:
            raise HTTPException(status_code=413, detail={"code": "question_too_large"})

        try:
            orchestrator = get_preview_orchestrator()
        except HTTPException:
            raise
        except Exception as exc:
            # Do not expose local paths, manifest details, or loader internals.
            raise HTTPException(
                status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
                detail={"code": "knowledge_base_unavailable", "message": "The pinned knowledge base could not be loaded"},
            ) from exc

        slots: asyncio.Semaphore = request.app.state.generation_slots
        try:
            await asyncio.wait_for(slots.acquire(), timeout=0.05)
        except TimeoutError as exc:
            raise HTTPException(
                status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
                detail={"code": "generation_busy", "message": "Local inference capacity is busy"},
                headers={"Retry-After": "2"},
            ) from exc

        try:
            result = await asyncio.wait_for(
                orchestrator.preview(payload),
                timeout=cfg.request_timeout_seconds,
            )
        except (TimeoutError, ModelTimedOut) as exc:
            raise HTTPException(
                status_code=status.HTTP_504_GATEWAY_TIMEOUT,
                detail={"code": "local_model_timeout", "message": "Local model response timed out"},
            ) from exc
        except ModelUnavailable as exc:
            raise HTTPException(
                status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
                detail={"code": "local_model_unavailable", "message": "Local model is unavailable"},
            ) from exc
        finally:
            slots.release()

        # Defense-in-depth: no response from this endpoint may become student-facing.
        result["contentVersion"] = payload.content_version
        result["knowledgeBaseReleaseId"] = payload.knowledge_base_release_id
        result["studentFacingEligible"] = False
        result["semanticEntailment"] = "not_performed"
        result["integrationStatus"] = "development_preview_only"
        result["previewOnly"] = True
        return result

    return app
