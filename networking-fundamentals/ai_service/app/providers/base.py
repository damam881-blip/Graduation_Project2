from __future__ import annotations

from dataclasses import dataclass
from typing import Any, Protocol


@dataclass(frozen=True)
class ModelResult:
    text: str
    model: str
    finish_reason: str | None = None
    prompt_tokens: int | None = None
    completion_tokens: int | None = None
    total_tokens: int | None = None


class ModelUnavailable(RuntimeError):
    """Raised when the local model provider is unavailable."""


class ModelTimedOut(TimeoutError):
    """Raised when local model generation exceeds its timeout."""


class ModelProvider(Protocol):
    """Interface implemented by all local model providers."""

    async def generate(
        self,
        messages: list[dict[str, str]],
        *,
        max_tokens: int,
        temperature: float,
        response_format: dict[str, Any] | None = None,
    ) -> ModelResult:
        ...

    async def ready(self) -> bool:
        ...