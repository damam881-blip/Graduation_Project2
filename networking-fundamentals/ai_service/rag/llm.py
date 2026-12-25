from __future__ import annotations

import json
import os
import urllib.request
from dataclasses import dataclass
from typing import Any

from .knowledge import RetrievedChunk


@dataclass
class GenerationResult:
    text: str
    model: str
    grounded: bool
    used_fallback: bool
    warning: str | None = None


class LLMAdapter:
    name = "base"

    def is_available(self) -> bool:
        return False

    def generate(self, *, question: str, context: str, language: str, history: list[dict[str, str]]) -> GenerationResult:
        raise NotImplementedError


class LlamaCppServerAdapter(LLMAdapter):
    """Adapter for a local llama.cpp server (OpenAI-compatible /completion endpoint)."""

    def __init__(self, base_url: str | None = None, model: str | None = None, timeout_s: int = 60, max_tokens: int = 256, temperature: float = 0.2):
        self.base_url = (base_url or os.environ.get("LOCAL_LLM_URL") or "http://127.0.0.1:8088").rstrip("/")
        self.model = model or os.environ.get("LOCAL_LLM_MODEL") or "local-gguf"
        self.timeout_s = timeout_s
        self.max_tokens = max_tokens
        self.temperature = temperature
        self.name = f"llama.cpp:{self.model}"

    def is_available(self) -> bool:
        try:
            req = urllib.request.Request(self.base_url + "/health", method="GET")
            with urllib.request.urlopen(req, timeout=2) as resp:
                return 200 <= resp.status < 300
        except Exception:
            # Some llama.cpp builds expose /v1/models instead.
            try:
                req = urllib.request.Request(self.base_url + "/v1/models", method="GET")
                with urllib.request.urlopen(req, timeout=2) as resp:
                    return 200 <= resp.status < 300
            except Exception:
                return False

    def generate(self, *, question: str, context: str, language: str, history: list[dict[str, str]]) -> GenerationResult:
        system = _system_prompt(language)
        prompt = _build_prompt(question=question, context=context, language=language, history=history)
        # Try OpenAI-compatible chat completions first.
        payload = {
            "model": self.model,
            "messages": [
                {"role": "system", "content": system},
                {"role": "user", "content": prompt},
            ],
            "temperature": self.temperature,
            "max_tokens": self.max_tokens,
        }
        body = json.dumps(payload).encode("utf-8")
        req = urllib.request.Request(
            self.base_url + "/v1/chat/completions",
            data=body,
            headers={"Content-Type": "application/json"},
            method="POST",
        )
        try:
            with urllib.request.urlopen(req, timeout=self.timeout_s) as resp:
                data = json.loads(resp.read().decode("utf-8"))
            text = (((data.get("choices") or [{}])[0].get("message") or {}).get("content") or "").strip()
            if not text:
                raise ValueError("empty model response")
            return GenerationResult(text=text, model=self.model, grounded=False, used_fallback=False)
        except Exception:
            # fallback to /completion
            comp = {
                "prompt": system + "\n\n" + prompt,
                "temperature": self.temperature,
                "n_predict": self.max_tokens,
            }
            req2 = urllib.request.Request(
                self.base_url + "/completion",
                data=json.dumps(comp).encode("utf-8"),
                headers={"Content-Type": "application/json"},
                method="POST",
            )
            with urllib.request.urlopen(req2, timeout=self.timeout_s) as resp:
                data = json.loads(resp.read().decode("utf-8"))
            text = (data.get("content") or "").strip()
            if not text:
                raise ValueError("empty model response")
            return GenerationResult(text=text, model=self.model, grounded=False, used_fallback=False)


class DeterministicFallbackAdapter(LLMAdapter):
    name = "grounded-retrieval-fallback"

    def is_available(self) -> bool:
        return True

    def generate(self, *, question: str, context: str, language: str, history: list[dict[str, str]]) -> GenerationResult:
        # The RAG service passes a prebuilt context; compose a safe extractive answer.
        if not context.strip():
            text = (
                "I could not find enough local knowledge to answer this question reliably."
                if language == "en"
                else "لم أجد معرفة محلية كافية للإجابة عن هذا السؤال بشكل موثوق."
            )
            return GenerationResult(text=text, model=self.name, grounded=False, used_fallback=True)
        if language == "ar":
            text = "استنادًا إلى المعرفة المحلية المسترجعة:\n\n" + context.strip()
        else:
            text = "Based on retrieved local knowledge:\n\n" + context.strip()
        return GenerationResult(text=text, model=self.name, grounded=True, used_fallback=True)


def _system_prompt(language: str) -> str:
    if language == "ar":
        return (
            "??? ???? ???? ?????? ??? ??????. "
            "????? ??? ??????? ??????? ?????? ????????? ???????? ?????? ???????? ?????? ??????? ?????? ??????? ??????? ??? ????? "
            "??? ????? ???? ???? ????? ?? ?????? ???????? ??????. "
            "?????? ??? ??? ???? ????????. ???? ?????? ??????? ????? ??????? ????. "
            "???? ??? ????? ????? ???????? ???????? ?????? ???????. "
            "??? ??? ?????? ??? ???? ?? ??? ?? ??? ??? ??? ????? ??? ?????. "
            "?? ????? ????? ?? ????? ?? ?????? ????. ?? ?????? ?????? ????? ????? ?????? ??????."
        )
    return (
        "You are a general technical educational tutor for students. "
        "You may explain networking, cybersecurity, programming, databases, operating systems, Linux, and related computing topics "
        "only when the locally retrieved context contains enough evidence. "
        "Use the same language as the user's question. Explain simply, with practical examples and clear structure. "
        "Distinguish general explanation from facts directly supported by the retrieved context. "
        "If the context is insufficient or not relevant, say so clearly and do not guess. "
        "Do not invent sources, citations, or lesson titles. Never present local reference IDs as real course lessons."
    )

def _build_prompt(*, question: str, context: str, language: str, history: list[dict[str, str]]) -> str:
    lines = []
    if history:
        lines.append("Conversation history:")
        for msg in history[-6:]:
            role = msg.get("role", "user")
            content = (msg.get("content") or "").strip()
            if content:
                lines.append(f"{role.upper()}: {content}")
        lines.append("")
    lines.append("Retrieved context:")
    lines.append(context if context.strip() else "(no relevant context found)")
    lines.append("")
    lines.append("Student question:")
    lines.append(question)
    lines.append("")
    if language == "ar":
        lines.append("??? ?????? ??????? ???. ???? ?????? ????? ??????? ??????. ??? ?? ???? ?????? ?????? ??? ??? ?????.")
    else:
        lines.append("Answer in English only. Explain clearly, concisely, and educationally. If the context does not cover the question, say so clearly.")
    return "\n".join(lines)


def select_adapter() -> LLMAdapter:
    # Prefer explicit local llama.cpp server when available.
    server = LlamaCppServerAdapter()
    if server.is_available():
        return server
    return DeterministicFallbackAdapter()
