from __future__ import annotations

import asyncio
import json
import re
import unittest
from dataclasses import replace
from pathlib import Path
from typing import Any

from fastapi.testclient import TestClient

from app.main import create_app
from app.providers.base import ModelResult, ModelTimedOut, ModelUnavailable
from app.settings import Settings


TOKEN = "test-only-internal-token"
ROOT = Path(__file__).resolve().parents[1]
RELEASE_DIR = ROOT / "fixtures" / "N5-KB-BATCH-01_RELEASE_v1.0.0"
RELEASE_ID = "N5-KB-BATCH-01-1.0.0"


class FakeGroundedProvider:
    def __init__(self, *, delay: float = 0.0, error=None):
        self.calls = 0
        self.delay = delay
        self.error = error
        self.last_messages = None
        self.last_response_format = None

    async def generate(
        self,
        messages,
        *,
        max_tokens: int,
        temperature: float,
        response_format: dict[str, Any] | None = None,
    ):
        self.calls += 1
        self.last_messages = messages
        self.last_response_format = response_format

        if self.delay:
            await asyncio.sleep(self.delay)

        if self.error:
            raise self.error

        # The user message contains one JSON payload after its first newline.
        payload = json.loads(
            messages[1]["content"].partition("\n")[2]
        )

        evidence = payload["evidence"][0]
        body = evidence["body"].strip()

        match = re.search(
            r".+?[.!؟](?:\s|$)",
            body,
            flags=re.S,
        )

        claim = match.group(0).strip() if match else body[:900]

        return ModelResult(
            text=json.dumps(
                {
                    "abstain": False,
                    "claims": [
                        {
                            "text": claim,
                            "evidenceChunkIds": [evidence["chunkId"]],
                        }
                    ],
                },
                ensure_ascii=False,
            ),
            model="fake-local-preview-model",
            finish_reason="stop",
        )

    async def ready(self):
        return self.error is None


def make_settings(**overrides):
    base = Settings(
        generation_enabled=True,
        internal_token=TOKEN,
        provider="llama_cpp",
        local_model_name="test-local-model",
        request_timeout_seconds=0.6,
        max_concurrent_generations=1,
        pinned_kb_release_id=RELEASE_ID,
        preview_endpoint_enabled=True,
        allow_unapproved_gate_preview=True,
        knowledge_base_release_dir=str(RELEASE_DIR),
        preview_top_k=5,
    )

    return replace(base, **overrides)


def make_payload(**overrides):
    data = {
        "language": "en",
        "question": "What does ARP do?",
        "contentVersion": "content-v1",
        "knowledgeBaseReleaseId": RELEASE_ID,
        "courseId": "networking-101",
        "lessonId": "subnetting-lesson",
    }

    data.update(overrides)
    return data


class InternalPreviewEndpointTests(unittest.TestCase):

    def test_all_preview_and_generation_flags_default_false(self):
        cfg = Settings()

        self.assertFalse(cfg.generation_enabled)
        self.assertFalse(cfg.preview_endpoint_enabled)
        self.assertFalse(cfg.allow_unapproved_gate_preview)

    def post(
        self,
        *,
        settings=None,
        provider=None,
        payload=None,
        token=TOKEN,
    ):
        app = create_app(
            settings or make_settings(),
            provider or FakeGroundedProvider(),
        )

        client = TestClient(app)

        headers = (
            {"X-AI-Internal-Token": token}
            if token is not None
            else {}
        )

        return client.post(
            "/internal/v1/preview-answer",
            headers=headers,
            json=payload if payload is not None else make_payload(),
        )

    def test_preview_endpoint_is_disabled_by_default(self):
        response = self.post(
            settings=make_settings(preview_endpoint_enabled=False)
        )

        self.assertEqual(response.status_code, 503)
        self.assertEqual(
            response.json()["detail"]["code"],
            "preview_endpoint_disabled",
        )

    def test_generation_must_be_enabled_separately(self):
        response = self.post(
            settings=make_settings(generation_enabled=False)
        )

        self.assertEqual(response.status_code, 503)
        self.assertEqual(
            response.json()["detail"]["code"],
            "generation_disabled",
        )

    def test_provisional_gate_preview_requires_explicit_opt_in(self):
        response = self.post(
            settings=make_settings(
                allow_unapproved_gate_preview=False
            )
        )

        self.assertEqual(response.status_code, 503)
        self.assertEqual(
            response.json()["detail"]["code"],
            "development_gate_preview_not_enabled",
        )

    def test_missing_internal_token_configuration_fails_closed(self):
        response = self.post(
            settings=make_settings(internal_token=""),
            token=None,
        )

        self.assertEqual(response.status_code, 503)
        self.assertEqual(
            response.json()["detail"]["code"],
            "internal_auth_not_configured",
        )

    def test_wrong_internal_token_is_rejected(self):
        response = self.post(token="wrong-token")

        self.assertEqual(response.status_code, 401)

    def test_frontend_mode_fields_are_rejected(self):
        payload = make_payload(
            uiMode="course",
            displayLabel="Course Tutor",
        )

        response = self.post(payload=payload)

        self.assertEqual(response.status_code, 422)

    def test_student_identity_and_quiz_fields_are_rejected(self):
        payload = make_payload(
            studentUid="student-123",
            isQuizActive=True,
            quizQuestionId="q-1",
        )

        response = self.post(payload=payload)

        self.assertEqual(response.status_code, 422)

    def test_pinned_kb_release_mismatch_is_rejected_before_model(self):
        provider = FakeGroundedProvider()

        response = self.post(
            provider=provider,
            payload=make_payload(
                knowledgeBaseReleaseId="N5-KB-OTHER"
            ),
        )

        self.assertEqual(response.status_code, 409)
        self.assertEqual(provider.calls, 0)

    def test_valid_preview_returns_citations_and_never_student_eligible(self):
        provider = FakeGroundedProvider()

        response = self.post(provider=provider)

        self.assertEqual(response.status_code, 200, response.text)

        body = response.json()

        self.assertEqual(provider.calls, 1)
        self.assertEqual(
            body["status"],
            "heuristic_checks_passed",
        )
        self.assertTrue(body["citations"])
        self.assertFalse(body["studentFacingEligible"])
        self.assertEqual(
            body["semanticEntailment"],
            "not_performed",
        )
        self.assertEqual(
            body["integrationStatus"],
            "development_preview_only",
        )
        self.assertTrue(body["previewOnly"])
        self.assertEqual(
            body["contentVersion"],
            "content-v1",
        )

    def test_question_outside_current_lesson_can_use_shared_kb(self):
        provider = FakeGroundedProvider()

        response = self.post(
            provider=provider,
            payload=make_payload(
                question="What does ARP do?",
                courseId="networking-101",
                lessonId="subnetting-lesson",
            ),
        )

        self.assertEqual(response.status_code, 200, response.text)

        body = response.json()

        self.assertEqual(
            body["retrieval"]["courseLessonPolicy"],
            "boost_only_never_filter",
        )
        self.assertEqual(
            body["retrieval"]["corpus"],
            "shared_networking_kb",
        )
        self.assertFalse(body["studentFacingEligible"])

    def test_course_and_lesson_context_are_optional(self):
        response = self.post(
            payload=make_payload(
                courseId=None,
                lessonId=None,
            )
        )

        self.assertEqual(response.status_code, 200, response.text)

    def test_lesson_requires_course_context(self):
        response = self.post(
            payload=make_payload(
                courseId=None,
                lessonId="lesson-1",
            )
        )

        self.assertEqual(response.status_code, 422)

    def test_out_of_scope_question_abstains_before_provider(self):
        provider = FakeGroundedProvider()

        response = self.post(
            provider=provider,
            payload=make_payload(
                question="Explain HTTP/3 and QUIC stream multiplexing."
            ),
        )

        self.assertEqual(response.status_code, 200, response.text)

        body = response.json()

        self.assertEqual(body["status"], "abstained")
        self.assertEqual(provider.calls, 0)
        self.assertFalse(body["studentFacingEligible"])

    def test_missing_or_invalid_kb_fixture_fails_closed(self):
        settings = make_settings(
            knowledge_base_release_dir=str(
                ROOT / "missing-kb-release"
            )
        )

        response = self.post(settings=settings)

        self.assertEqual(response.status_code, 503)
        self.assertEqual(
            response.json()["detail"]["code"],
            "knowledge_base_unavailable",
        )

    def test_model_timeout_maps_to_504(self):
        provider = FakeGroundedProvider(
            error=ModelTimedOut("test timeout")
        )

        response = self.post(provider=provider)

        self.assertEqual(response.status_code, 504)
        self.assertEqual(
            response.json()["detail"]["code"],
            "local_model_timeout",
        )

    def test_model_unavailable_maps_to_503(self):
        provider = FakeGroundedProvider(
            error=ModelUnavailable("test unavailable")
        )

        response = self.post(provider=provider)

        self.assertEqual(response.status_code, 503)
        self.assertEqual(
            response.json()["detail"]["code"],
            "local_model_unavailable",
        )


if __name__ == "__main__":
    unittest.main(verbosity=2)