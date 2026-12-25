from __future__ import annotations

from typing import Any

from app.providers.base import ModelResult, ModelUnavailable


class DisabledProvider:
    async def generate(
        self,
        messages: list[dict[str, str]],
        *,
        max_tokens: int,
        temperature: float,
        response_format: dict[str, Any] | None = None,
    ) -> ModelResult:
        raise ModelUnavailable(
            "No local model provider has been configured"
        )

    async def ready(self) -> bool:
        return False