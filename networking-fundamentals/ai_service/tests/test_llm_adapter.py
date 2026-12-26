from __future__ import annotations

import io
import json
import urllib.error

import pytest

from rag.llm import LlamaCppServerAdapter


class _FakeResponse:
    def __init__(self, payload: dict):
        self._payload = payload

    def read(self):
        return json.dumps(self._payload).encode("utf-8")

    def __enter__(self):
        return self

    def __exit__(self, exc_type, exc, tb):
        return False

    @property
    def status(self):
        return 200


def test_build_chat_payload_contains_required_qwen3_settings():
    adapter = LlamaCppServerAdapter(base_url="http://127.0.0.1:8088", model="Qwen3-0.6B-Q4_K_M.gguf")
    payload = adapter._build_chat_payload(question="What is TCP?", context="TCP is reliable.", language="en", history=[])

    assert payload["model"] == "Qwen3-0.6B-Q4_K_M.gguf"
    assert payload["temperature"] == 0.7
    assert payload["top_p"] == 0.8
    assert payload["top_k"] == 20
    assert payload["min_p"] == 0
    assert payload["presence_penalty"] == 1.5
    assert payload["max_tokens"] == 256
    assert payload["chat_template_kwargs"] == {"enable_thinking": False}
    assert payload["messages"][0]["role"] == "system"
    assert payload["messages"][1]["role"] == "user"
    assert "TCP is reliable." in payload["messages"][1]["content"]


def test_chat_template_kwargs_serializes_enable_thinking_as_json_false():
    adapter = LlamaCppServerAdapter()
    payload = adapter._build_chat_payload(question="Q", context="C", language="en", history=[])
    body = json.dumps(payload)
    # Must be the JSON boolean false, not the string "false".
    assert '"enable_thinking": false' in body
    assert '"enable_thinking": "false"' not in body


def test_generate_parses_chat_completion_content(monkeypatch):
    adapter = LlamaCppServerAdapter(base_url="http://127.0.0.1:8088", model="local-gguf")
    captured = {}

    def fake_urlopen(req, timeout=0):
        captured["url"] = req.full_url
        captured["timeout"] = timeout
        captured["body"] = json.loads(req.data.decode("utf-8"))
        return _FakeResponse({"choices": [{"message": {"content": "  Hello from model  "}}]})

    monkeypatch.setattr("urllib.request.urlopen", fake_urlopen)
    result = adapter.generate(question="What is TCP?", context="ctx", language="en", history=[])

    assert result.text == "Hello from model"
    assert result.model == "local-gguf"
    assert result.used_fallback is False
    assert result.grounded is False
    assert captured["url"].endswith("/v1/chat/completions")
    assert captured["body"]["chat_template_kwargs"]["enable_thinking"] is False


def test_generate_raises_on_empty_chat_response_then_uses_completion(monkeypatch):
    adapter = LlamaCppServerAdapter(base_url="http://127.0.0.1:8088", model="local-gguf")
    calls = []

    def fake_urlopen(req, timeout=0):
        calls.append(req.full_url)
        if req.full_url.endswith("/v1/chat/completions"):
            return _FakeResponse({"choices": [{"message": {"content": "   "}}]})
        return _FakeResponse({"content": "completion fallback text"})

    monkeypatch.setattr("urllib.request.urlopen", fake_urlopen)
    result = adapter.generate(question="Q", context="C", language="en", history=[])
    assert result.text == "completion fallback text"
    assert calls[-1].endswith("/completion")


def test_generate_raises_on_malformed_response_then_completion_failure(monkeypatch):
    adapter = LlamaCppServerAdapter(base_url="http://127.0.0.1:8088", model="local-gguf")

    def fake_urlopen(req, timeout=0):
        return _FakeResponse({"unexpected": "shape"})

    monkeypatch.setattr("urllib.request.urlopen", fake_urlopen)
    with pytest.raises(ValueError):
        adapter.generate(question="Q", context="C", language="en", history=[])


def test_generate_connection_failure_surfaces_when_completion_also_fails(monkeypatch):
    adapter = LlamaCppServerAdapter(base_url="http://127.0.0.1:8088", model="local-gguf")

    def fake_urlopen(req, timeout=0):
        raise urllib.error.URLError("connection refused")

    monkeypatch.setattr("urllib.request.urlopen", fake_urlopen)
    with pytest.raises(urllib.error.URLError):
        adapter.generate(question="Q", context="C", language="en", history=[])


def test_generate_timeout_surfaces_when_completion_also_fails(monkeypatch):
    adapter = LlamaCppServerAdapter(base_url="http://127.0.0.1:8088", model="local-gguf")

    def fake_urlopen(req, timeout=0):
        raise TimeoutError("timed out")

    monkeypatch.setattr("urllib.request.urlopen", fake_urlopen)
    with pytest.raises(TimeoutError):
        adapter.generate(question="Q", context="C", language="en", history=[])


def test_direct_payload_has_no_retrieved_context_and_same_qwen3_settings():
    adapter = LlamaCppServerAdapter(base_url="http://127.0.0.1:8088", model="Qwen3-0.6B-Q4_K_M.gguf")
    payload = adapter._build_direct_payload(question="What is TCP?", language="en")
    prompt = payload["messages"][1]["content"]

    assert "What is TCP?" in prompt
    assert "general knowledge" in prompt
    assert "Retrieved context:" not in prompt
    assert payload["temperature"] == 0.7
    assert payload["top_p"] == 0.8
    assert payload["top_k"] == 20
    assert payload["min_p"] == 0
    assert payload["presence_penalty"] == 1.5
    assert payload["max_tokens"] == 256
    assert payload["chat_template_kwargs"] == {"enable_thinking": False}


def test_direct_generate_calls_chat_completion_without_context(monkeypatch):
    adapter = LlamaCppServerAdapter(base_url="http://127.0.0.1:8088", model="local-gguf")
    captured = {}

    def fake_urlopen(req, timeout=0):
        captured["url"] = req.full_url
        captured["body"] = json.loads(req.data.decode("utf-8"))
        return _FakeResponse({"choices": [{"message": {"content": "direct answer"}}]})

    monkeypatch.setattr("urllib.request.urlopen", fake_urlopen)
    result = adapter.generate_direct(question="Q", language="en")

    assert result.text == "direct answer"
    assert result.grounded is False
    assert result.used_fallback is False
    assert captured["url"].endswith("/v1/chat/completions")
    assert "Retrieved context:" not in captured["body"]["messages"][1]["content"]
