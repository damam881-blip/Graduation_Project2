from __future__ import annotations

import asyncio
import unittest

import httpx
from dataclasses import replace

from fastapi.testclient import TestClient

from app.main import create_app
from app.providers.base import ModelResult, ModelTimedOut, ModelUnavailable
from app.settings import Settings


TOKEN = "test-only-internal-token"


def settings(**overrides):
    base = Settings(
        generation_enabled=True,
        internal_token=TOKEN,
        provider="llama_cpp",
        local_model_name="test-model",
        request_timeout_seconds=0.5,
        max_concurrent_generations=1,
        pinned_kb_release_id="N5-KB-BATCH-01-1.0.0",
    )
    return replace(base, **overrides)


def payload(**overrides):
    evidence = {
        "chunkId": "KU-IP-001:structure:en",
        "unitId": "KU-IP-001",
        "sectionId": "structure",
        "language": "en",
        "releaseId": "N5-KB-BATCH-01-1.0.0",
        "approvalStatus": "approved",
        "heading": "IPv4 address structure",
        "body": "An IPv4 address is 32 bits and is commonly shown as four octets.",
        "sourceRefs": [{
            "sourceId": "RFC-0791",
            "title": "RFC 791 — Internet Protocol",
            "url": "https://www.rfc-editor.org/rfc/rfc791",
            "relevantSections": "§2.1",
            "reviewStatus": "Verified — reviewed source",
        }],
    }
    data = {
        "language": "en",
        "question": "How many bits are in an IPv4 address?",
        "contentVersion": "test-content-v003",
        "knowledgeBaseReleaseId": "N5-KB-BATCH-01-1.0.0",
        "evidence": [evidence],
    }
    data.update(overrides)
    return data


class FakeProvider:
    def __init__(self, result=None, error=None, delay=0.0):
        self.result = result or ModelResult(
            text="An IPv4 address contains 32 bits.",
            model="fake-local-model",
            finish_reason="stop",
            prompt_tokens=30,
            completion_tokens=8,
            total_tokens=38,
        )
        self.error = error
        self.delay = delay
        self.calls = 0

    async def generate(self, messages, *, max_tokens, temperature):
        self.calls += 1
        if self.delay:
            await asyncio.sleep(self.delay)
        if self.error:
            raise self.error
        return self.result

    async def ready(self):
        return self.error is None


class N503ApiTests(unittest.TestCase):
    def test_existing_live_health_contract_is_preserved(self):
        client = TestClient(create_app(settings(generation_enabled=False), FakeProvider()))
        response = client.get("/health/live")
        self.assertEqual(response.status_code, 200)
        self.assertEqual(response.json(), {"status": "ok", "service": "networking-ai"})

    def test_generation_disabled_by_default_policy(self):
        client = TestClient(create_app(settings(generation_enabled=False), FakeProvider()))
        response = client.post(
            "/internal/v1/generate-draft",
            headers={"X-AI-Internal-Token": TOKEN},
            json=payload(),
        )
        self.assertEqual(response.status_code, 503)
        self.assertEqual(response.json()["detail"]["code"], "generation_disabled")

    def test_missing_internal_token_fails_closed(self):
        client = TestClient(create_app(settings(internal_token=""), FakeProvider()))
        response = client.post("/internal/v1/generate-draft", json=payload())
        self.assertEqual(response.status_code, 503)
        self.assertEqual(response.json()["detail"]["code"], "internal_auth_not_configured")

    def test_wrong_internal_token_rejected(self):
        client = TestClient(create_app(settings(), FakeProvider()))
        response = client.post(
            "/internal/v1/generate-draft",
            headers={"X-AI-Internal-Token": "wrong"},
            json=payload(),
        )
        self.assertEqual(response.status_code, 401)

    def test_valid_request_returns_internal_unvalidated_draft(self):
        client = TestClient(create_app(settings(), FakeProvider()))
        response = client.post(
            "/internal/v1/generate-draft",
            headers={"X-AI-Internal-Token": TOKEN},
            json=payload(),
        )
        self.assertEqual(response.status_code, 200)
        body = response.json()
        self.assertEqual(body["draftAnswer"], "An IPv4 address contains 32 bits.")
        self.assertEqual(body["groundingStatus"], "not_validated")
        self.assertTrue(body["finalizationRequired"])
        self.assertEqual(body["contentVersion"], "test-content-v003")

    def test_wrong_kb_release_rejected(self):
        client = TestClient(create_app(settings(), FakeProvider()))
        data = payload(knowledgeBaseReleaseId="other-release")
        response = client.post(
            "/internal/v1/generate-draft",
            headers={"X-AI-Internal-Token": TOKEN}, json=data,
        )
        self.assertEqual(response.status_code, 409)
        self.assertEqual(response.json()["detail"]["code"], "kb_release_mismatch")

    def test_evidence_language_must_match_request(self):
        client = TestClient(create_app(settings(), FakeProvider()))
        data = payload(language="ar")
        response = client.post(
            "/internal/v1/generate-draft",
            headers={"X-AI-Internal-Token": TOKEN}, json=data,
        )
        self.assertEqual(response.status_code, 422)

    def test_unverified_source_is_rejected(self):
        client = TestClient(create_app(settings(), FakeProvider()))
        data = payload()
        data["evidence"][0]["sourceRefs"][0]["reviewStatus"] = "Pending review"
        response = client.post(
            "/internal/v1/generate-draft",
            headers={"X-AI-Internal-Token": TOKEN}, json=data,
        )
        self.assertEqual(response.status_code, 422)

    def test_learning_context_is_optional_for_every_ui_entry_label(self):
        client = TestClient(create_app(settings(), FakeProvider()))
        response = client.post(
            "/internal/v1/generate-draft",
            headers={"X-AI-Internal-Token": TOKEN}, json=payload(),
        )
        self.assertEqual(response.status_code, 200)

    def test_course_and_lesson_context_are_optional_additive_metadata(self):
        client = TestClient(create_app(settings(), FakeProvider()))
        data = payload(courseId="networking-101", lessonId="lesson-01")
        response = client.post(
            "/internal/v1/generate-draft",
            headers={"X-AI-Internal-Token": TOKEN}, json=data,
        )
        self.assertEqual(response.status_code, 200)

    def test_lesson_context_requires_course_context(self):
        client = TestClient(create_app(settings(), FakeProvider()))
        data = payload(lessonId="lesson-01")
        response = client.post(
            "/internal/v1/generate-draft",
            headers={"X-AI-Internal-Token": TOKEN}, json=data,
        )
        self.assertEqual(response.status_code, 422)

    def test_frontend_tutor_mode_is_not_part_of_internal_ai_contract(self):
        client = TestClient(create_app(settings(), FakeProvider()))
        data = payload(uiMode="course", displayLabel="Course Tutor")
        response = client.post(
            "/internal/v1/generate-draft",
            headers={"X-AI-Internal-Token": TOKEN}, json=data,
        )
        self.assertEqual(response.status_code, 422)

    def test_empty_evidence_rejected(self):
        client = TestClient(create_app(settings(), FakeProvider()))
        data = payload(evidence=[])
        response = client.post(
            "/internal/v1/generate-draft",
            headers={"X-AI-Internal-Token": TOKEN}, json=data,
        )
        self.assertEqual(response.status_code, 422)

    def test_extra_request_fields_rejected(self):
        client = TestClient(create_app(settings(), FakeProvider()))
        data = payload(firebaseToken="must-not-be-sent")
        response = client.post(
            "/internal/v1/generate-draft",
            headers={"X-AI-Internal-Token": TOKEN}, json=data,
        )
        self.assertEqual(response.status_code, 422)

    def test_provider_unavailable_maps_to_503(self):
        client = TestClient(create_app(settings(), FakeProvider(error=ModelUnavailable("offline"))))
        response = client.post(
            "/internal/v1/generate-draft",
            headers={"X-AI-Internal-Token": TOKEN}, json=payload(),
        )
        self.assertEqual(response.status_code, 503)
        self.assertEqual(response.json()["detail"]["code"], "local_model_unavailable")

    def test_provider_timeout_maps_to_504(self):
        client = TestClient(create_app(settings(), FakeProvider(error=ModelTimedOut("timeout"))))
        response = client.post(
            "/internal/v1/generate-draft",
            headers={"X-AI-Internal-Token": TOKEN}, json=payload(),
        )
        self.assertEqual(response.status_code, 504)
        self.assertEqual(response.json()["detail"]["code"], "local_model_timeout")

    def test_llama_cpp_url_must_be_loopback(self):
        with self.assertRaises(ValueError):
            settings(llama_cpp_base_url="https://example.com/v1").validate()

    def test_ready_reports_not_ready_when_generation_disabled(self):
        client = TestClient(create_app(settings(generation_enabled=False), FakeProvider()))
        response = client.get("/health/ready")
        self.assertEqual(response.status_code, 200)
        self.assertEqual(response.json()["status"], "not_ready")

    def test_evidence_budget_returns_413(self):
        client = TestClient(create_app(settings(max_evidence_chars=10), FakeProvider()))
        response = client.post(
            "/internal/v1/generate-draft",
            headers={"X-AI-Internal-Token": TOKEN}, json=payload(),
        )
        self.assertEqual(response.status_code, 413)
        self.assertEqual(response.json()["detail"]["code"], "evidence_too_large")

    def test_evidence_release_mismatch_returns_409(self):
        client = TestClient(create_app(settings(), FakeProvider()))
        data = payload()
        data["evidence"][0]["releaseId"] = "other-release"
        response = client.post(
            "/internal/v1/generate-draft",
            headers={"X-AI-Internal-Token": TOKEN}, json=data,
        )
        self.assertEqual(response.status_code, 409)
        self.assertEqual(response.json()["detail"]["code"], "kb_release_mismatch")

    def test_concurrency_budget_returns_503_when_slot_is_busy(self):
        async def scenario():
            provider = FakeProvider(delay=0.25)
            app = create_app(settings(max_concurrent_generations=1), provider)
            transport = httpx.ASGITransport(app=app)
            async with httpx.AsyncClient(transport=transport, base_url="http://test") as client:
                headers = {"X-AI-Internal-Token": TOKEN}
                first_task = asyncio.create_task(
                    client.post("/internal/v1/generate-draft", headers=headers, json=payload())
                )
                await asyncio.sleep(0.04)
                second = await client.post(
                    "/internal/v1/generate-draft", headers=headers, json=payload()
                )
                first = await first_task
                return first, second

        first, second = asyncio.run(scenario())
        self.assertEqual(first.status_code, 200)
        self.assertEqual(second.status_code, 503)
        self.assertEqual(second.json()["detail"]["code"], "generation_busy")


if __name__ == "__main__":
    unittest.main(verbosity=2)
