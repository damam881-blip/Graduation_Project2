from __future__ import annotations

from typing import Any

import httpx

from app.providers.base import ModelResult, ModelTimedOut, ModelUnavailable


class LlamaCppLocalProvider:
    """Adapter for a loopback llama.cpp server exposing OpenAI-compatible routes."""

    def __init__(
        self,
        *,
        base_url: str,
        model_name: str,
        timeout_seconds: float,
    ):
        self.base_url = base_url.rstrip("/")
        self.model_name = model_name
        self.timeout_seconds = timeout_seconds

    async def generate(
        self,
        messages: list[dict[str, str]],
        *,
        max_tokens: int,
        temperature: float,
        response_format: dict[str, Any] | None = None,
    ) -> ModelResult:
        payload: dict[str, Any] = {
            "model": self.model_name,
            "messages": messages,
            "temperature": temperature,
            "max_tokens": max_tokens,
            "stream": False,
            # Qwen3 otherwise spends the output budget on hidden reasoning.
            "chat_template_kwargs": {"enable_thinking": False},
        }

        # Add constrained JSON output when a schema is supplied.
        if response_format is not None:
            payload["response_format"] = response_format

        try:
            async with httpx.AsyncClient(
                timeout=self.timeout_seconds
            ) as client:
                response = await client.post(
                    f"{self.base_url}/chat/completions",
                    json=payload,
                )
                response.raise_for_status()
                data = response.json()

        except httpx.TimeoutException as exc:
            raise ModelTimedOut(
                "Local model generation timed out"
            ) from exc

        except (
            httpx.ConnectError,
            httpx.NetworkError,
            httpx.HTTPStatusError,
        ) as exc:
            raise ModelUnavailable(
                "Local model server is unavailable"
            ) from exc

        except ValueError as exc:
            raise ModelUnavailable(
                "Local model returned invalid JSON"
            ) from exc

        try:
            choice = data["choices"][0]
            text = choice["message"]["content"]

            if not isinstance(text, str) or not text.strip():
                raise ValueError("empty model output")

            usage = data.get("usage") or {}

            return ModelResult(
                text=text.strip(),
                model=str(data.get("model") or self.model_name),
                finish_reason=choice.get("finish_reason"),
                prompt_tokens=usage.get("prompt_tokens"),
                completion_tokens=usage.get("completion_tokens"),
                total_tokens=usage.get("total_tokens"),
            )

        except (
            KeyError,
            IndexError,
            TypeError,
            ValueError,
        ) as exc:
            raise ModelUnavailable(
                "Local model returned an unexpected response shape"
            ) from exc

    async def ready(self) -> bool:
        try:
            async with httpx.AsyncClient(
                timeout=min(self.timeout_seconds, 2.0)
            ) as client:
                response = await client.get(
                    f"{self.base_url}/models"
                )
                return response.is_success

        except httpx.HTTPError:
            return False