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
    """Adapter for a local llama.cpp server (OpenAI-compatible /v1/chat/completions endpoint)."""

    def __init__(
        self,
        base_url: str | None = None,
        model: str | None = None,
        timeout_s: int = 60,
        max_tokens: int = 256,
        temperature: float = 0.7,
        top_p: float = 0.8,
        top_k: int = 20,
        min_p: float = 0,
        presence_penalty: float = 1.5,
        chat_template_kwargs: dict[str, Any] | None = None,
    ):
        self.base_url = (base_url or os.environ.get("LOCAL_LLM_URL") or "http://127.0.0.1:8088").rstrip("/")
        self.model = model or os.environ.get("LOCAL_LLM_MODEL") or "local-gguf"
        self.timeout_s = int(os.environ.get("LOCAL_LLM_TIMEOUT_SECONDS", str(timeout_s)))
        self.max_tokens = int(os.environ.get("LOCAL_LLM_MAX_TOKENS", str(max_tokens)))
        self.temperature = float(os.environ.get("LOCAL_LLM_TEMPERATURE", str(temperature)))
        self.top_p = top_p
        self.top_k = top_k
        self.min_p = min_p
        self.presence_penalty = presence_penalty
        # Qwen3: disable thinking/reasoning mode so answer goes to content.
        self.chat_template_kwargs = {"enable_thinking": False} if chat_template_kwargs is None else dict(chat_template_kwargs)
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

    def _build_messages_payload(self, system: str, prompt: str) -> dict[str, Any]:
        return {
            "model": self.model,
            "messages": [
                {"role": "system", "content": system},
                {"role": "user", "content": prompt},
            ],
            "temperature": self.temperature,
            "top_p": self.top_p,
            "top_k": self.top_k,
            "min_p": self.min_p,
            "presence_penalty": self.presence_penalty,
            "max_tokens": self.max_tokens,
            "chat_template_kwargs": dict(self.chat_template_kwargs),
        }

    def _build_chat_payload(self, *, question: str, context: str, language: str, history: list[dict[str, str]]) -> dict[str, Any]:
        system = _system_prompt(language)
        prompt = _build_prompt(question=question, context=context, language=language, history=history)
        return self._build_messages_payload(system, prompt)

    def _build_direct_payload(self, *, question: str, language: str) -> dict[str, Any]:
        system = _direct_system_prompt(language)
        prompt = _build_direct_prompt(question=question, language=language)
        return self._build_messages_payload(system, prompt)

    def _request_text(self, payload: dict[str, Any], completion_payload: dict[str, Any]) -> str:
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
            return text
        except Exception:
            # Fallback to the plain /completion endpoint for older llama.cpp builds.
            req2 = urllib.request.Request(
                self.base_url + "/completion",
                data=json.dumps(completion_payload).encode("utf-8"),
                headers={"Content-Type": "application/json"},
                method="POST",
            )
            with urllib.request.urlopen(req2, timeout=self.timeout_s) as resp:
                data = json.loads(resp.read().decode("utf-8"))
            text = (data.get("content") or "").strip()
            if not text:
                raise ValueError("empty model response")
            return text

    def generate(self, *, question: str, context: str, language: str, history: list[dict[str, str]]) -> GenerationResult:
        payload = self._build_chat_payload(question=question, context=context, language=language, history=history)
        system = _system_prompt(language)
        prompt = _build_prompt(question=question, context=context, language=language, history=history)
        completion_payload = {
            "prompt": system + "\n\n" + prompt,
            "temperature": self.temperature,
            "n_predict": self.max_tokens,
        }
        text = self._request_text(payload, completion_payload)
        return GenerationResult(text=text, model=self.model, grounded=False, used_fallback=False)

    def generate_direct(self, *, question: str, language: str) -> GenerationResult:
        """Direct no-retrieval baseline used by the bilingual comparison eval."""
        payload = self._build_direct_payload(question=question, language=language)
        system = _direct_system_prompt(language)
        prompt = _build_direct_prompt(question=question, language=language)
        completion_payload = {
            "prompt": system + "\n\n" + prompt,
            "temperature": self.temperature,
            "n_predict": self.max_tokens,
        }
        text = self._request_text(payload, completion_payload)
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
            "أنت معلم تقني تعليمي عام للطلاب. "
            "يمكنك شرح الشبكات والأمن السيبراني والبرمجة وقواعد البيانات وأنظمة التشغيل ولينكس والمواضيع الحاسوبية ذات الصلة "
            "فقط عندما يحتوي السياق المسترجع محليًا على أدلة كافية. "
            "استخدم لغة سؤال المستخدم نفسها. اشرح ببساطة مع أمثلة عملية وتنظيم واضح. "
            "ميّز بين الشرح العام والحقائق المدعومة مباشرة بالسياق المسترجع. "
            "إذا كان السياق غير كافٍ أو غير وثيق الصلة، فقل ذلك بوضوح ولا تخمّن. "
            "لا تختلق مصادر أو استشهادات أو عناوين دروس. لا تقدّم معرّفات المراجع المحلية كأنها دروس حقيقية."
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

def _direct_system_prompt(language: str) -> str:
    if language == "ar":
        return (
            "أنت معلم تقني تعليمي عام للطلاب. "
            "أجب من معرفتك العامة فقط، لأنه لا يوجد سياق مسترجع في هذا الوضع. "
            "استخدم لغة سؤال المستخدم نفسها. اشرح بوضوح وإيجاز وبأسلوب تعليمي. "
            "لا تخترع مصادر أو استشهادات أو عناوين دروس."
        )
    return (
        "You are a general technical educational tutor for students. "
        "Answer from your general knowledge only; no retrieved context is provided in this mode. "
        "Use the same language as the user's question. Explain clearly, concisely, and educationally. "
        "Do not invent sources, citations, or lesson titles."
    )


def _build_direct_prompt(*, question: str, language: str) -> str:
    if language == "ar":
        return (
            "أجب عن سؤال الطالب التالي من معرفتك العامة فقط، دون سياق مسترجع:\n\n"
            f"{question}\n\n"
            "أجب باللغة العربية فقط."
        )
    return (
        "Answer the following student question from general knowledge only, with no retrieved context:\n\n"
        f"{question}\n\n"
        "Answer in English only."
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
        lines.append("أجب باللغة العربية فقط. اشرح بوضوح وإيجاز وبأسلوب تعليمي. إذا لم يغطِّ السياق السؤال فقل ذلك بوضوح.")
    else:
        lines.append("Answer in English only. Explain clearly, concisely, and educationally. If the context does not cover the question, say so clearly.")
    return "\n".join(lines)


def select_adapter() -> LLMAdapter:
    # Prefer explicit local llama.cpp server when available.
    server = LlamaCppServerAdapter()
    if server.is_available():
        return server
    return DeterministicFallbackAdapter()
