from __future__ import annotations

import os
from dataclasses import dataclass
from urllib.parse import urlsplit


class ConfigurationError(ValueError):
    pass


def _bool(name: str, default: bool) -> bool:
    raw = os.getenv(name)
    if raw is None:
        return default
    return raw.strip().lower() in {"1", "true", "yes", "on"}


def _int(name: str, default: int) -> int:
    raw = os.getenv(name)
    if raw is None or not raw.strip():
        return default
    try:
        return int(raw)
    except ValueError as exc:
        raise ConfigurationError(f"{name} must be an integer") from exc


def _float(name: str, default: float) -> float:
    raw = os.getenv(name)
    if raw is None or not raw.strip():
        return default
    try:
        return float(raw)
    except ValueError as exc:
        raise ConfigurationError(f"{name} must be numeric") from exc


@dataclass(frozen=True)
class Settings:
    generation_enabled: bool = False
    internal_token: str = ""
    provider: str = "disabled"
    local_model_name: str = "local-model-not-selected"
    llama_cpp_base_url: str = "http://127.0.0.1:8080/v1"
    request_timeout_seconds: float = 60.0
    max_concurrent_generations: int = 1
    max_question_chars: int = 4000
    max_evidence_items: int = 5
    max_evidence_chars: int = 16000
    max_output_tokens: int = 512
    temperature: float = 0.2
    pinned_kb_release_id: str = "N5-KB-BATCH-01-1.0.0"
    # Internal preview flags are deliberately opt-in and remain disabled by default.
    preview_endpoint_enabled: bool = False
    allow_unapproved_gate_preview: bool = False
    knowledge_base_release_dir: str = "fixtures/N5-KB-BATCH-01_RELEASE_v1.0.0"
    preview_top_k: int = 5

    @classmethod
    def from_env(cls) -> "Settings":
        settings = cls(
            generation_enabled=_bool("AI_GENERATION_ENABLED", False),
            internal_token=os.getenv("AI_INTERNAL_TOKEN", "").strip(),
            provider=os.getenv("AI_PROVIDER", "disabled").strip().lower(),
            local_model_name=os.getenv("LOCAL_MODEL_NAME", "local-model-not-selected").strip(),
            llama_cpp_base_url=os.getenv(
                "LLAMA_CPP_BASE_URL", "http://127.0.0.1:8080/v1"
            ).rstrip("/"),
            request_timeout_seconds=_float("AI_REQUEST_TIMEOUT_SECONDS", 60.0),
            max_concurrent_generations=_int("AI_MAX_CONCURRENT_GENERATIONS", 1),
            max_question_chars=_int("AI_MAX_QUESTION_CHARS", 4000),
            max_evidence_items=_int("AI_MAX_EVIDENCE_ITEMS", 5),
            max_evidence_chars=_int("AI_MAX_EVIDENCE_CHARS", 16000),
            max_output_tokens=_int("AI_MAX_OUTPUT_TOKENS", 512),
            temperature=_float("AI_TEMPERATURE", 0.2),
            pinned_kb_release_id=os.getenv(
                "AI_PINNED_KB_RELEASE_ID", "N5-KB-BATCH-01-1.0.0"
            ).strip(),
            preview_endpoint_enabled=_bool("AI_PREVIEW_ENDPOINT_ENABLED", False),
            allow_unapproved_gate_preview=_bool("AI_ALLOW_UNAPPROVED_GATE_PREVIEW", False),
            knowledge_base_release_dir=os.getenv(
                "AI_KB_RELEASE_DIR", "fixtures/N5-KB-BATCH-01_RELEASE_v1.0.0"
            ).strip(),
            preview_top_k=_int("AI_PREVIEW_TOP_K", 5),
        )
        settings.validate()
        return settings

    def validate(self) -> None:
        if self.provider not in {"disabled", "llama_cpp"}:
            raise ConfigurationError("AI_PROVIDER must be 'disabled' or 'llama_cpp'")
        if self.request_timeout_seconds <= 0:
            raise ConfigurationError("AI_REQUEST_TIMEOUT_SECONDS must be positive")
        if self.max_concurrent_generations < 1:
            raise ConfigurationError("AI_MAX_CONCURRENT_GENERATIONS must be at least 1")
        if self.max_question_chars < 1 or self.max_evidence_items < 1:
            raise ConfigurationError("Input limits must be positive")
        if self.max_evidence_chars < 1 or self.max_output_tokens < 1:
            raise ConfigurationError("Evidence/output limits must be positive")
        if not 0 <= self.temperature <= 2:
            raise ConfigurationError("AI_TEMPERATURE must be between 0 and 2")
        if not self.pinned_kb_release_id:
            raise ConfigurationError("AI_PINNED_KB_RELEASE_ID cannot be empty")
        if not self.knowledge_base_release_dir:
            raise ConfigurationError("AI_KB_RELEASE_DIR cannot be empty")
        if not 1 <= self.preview_top_k <= 5:
            raise ConfigurationError("AI_PREVIEW_TOP_K must be between 1 and 5")
        if self.provider == "llama_cpp":
            parsed = urlsplit(self.llama_cpp_base_url)
            if parsed.scheme != "http" or parsed.hostname not in {
                "127.0.0.1", "localhost", "::1"
            }:
                raise ConfigurationError(
                    "llama.cpp must use a local loopback HTTP endpoint; remote inference is not allowed"
                )
            if not parsed.path.endswith("/v1"):
                raise ConfigurationError("LLAMA_CPP_BASE_URL must end in /v1")

