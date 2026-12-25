from __future__ import annotations

import asyncio
import json
import re
import unittest
from pathlib import Path
from typing import Any

from app.n5_04 import (
    SharedKnowledgeRetriever,
    UnifiedAnswerPreviewRequest,
    UnifiedTutorOrchestrator,
)
from app.providers.base import ModelResult


ROOT = Path(__file__).resolve().parents[1]
RELEASE_DIR = ROOT / "fixtures" / "N5-KB-BATCH-01_RELEASE_v1.0.0"
RELEASE_ID = "N5-KB-BATCH-01-1.0.0"


class FakeGroundedProvider:
    def __init__(self):
        self.calls = 0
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

        user_content = messages[1]["content"]

        # English and Arabic prompts use different localized labels.
        # The structured evidence payload is the final JSON object.
        payload = json.loads(
            user_content[user_content.rfind("\n") + 1 :]
        )

        claims = []
        student_question = payload.get("studentQuestion", "")
        gateway_match = re.search(
            r"البوابة\s+الافتراضية\s+((?:\d{1,3}\.){3}\d{1,3})",
            student_question,
        )

        # Generate one independently linked claim for every evidence chunk.
        all_evidence_ids = [item["chunkId"] for item in payload["evidence"]]
        for item in payload["evidence"]:
            body = item["body"].strip()

            # Use a complete first sentence copied from approved evidence.
            sentence_match = re.search(
                r".+?[.!؟](?:\s|$)",
                body,
                flags=re.S,
            )

            claim_text = (
                sentence_match.group(0).strip()
                if sentence_match
                else body[:900]
            )

            # For an explicitly labelled remote-subnet scenario, the fake
            # provider models the documented next-hop rule using the student's
            # scenario value. This keeps the integration test semantically
            # aligned with the production finalizer without weakening it.
            claim_chunk_ids = [item["chunkId"]]
            if (
                item["chunkId"] == "KU-NET-003:remote-subnet:ar"
                and gateway_match
            ):
                gateway_ip = gateway_match.group(1)
                claim_text = (
                    "عندما تكون الوجهة في شبكة بعيدة، يستعلم المرسل باستخدام ARP "
                    "عن عنوان MAC المقابل لعنوان IPv4 الخاص بالواجهة المحلية للقفزة "
                    f"التالية، وهي البوابة الافتراضية {gateway_ip}. ويظل عنوان IPv4 "
                    "البعيد هو عنوان وجهة حزمة IP."
                )
                # This combined claim depends on both the routing next-hop
                # evidence and the separate ARP mapping evidence.
                claim_chunk_ids = [
                    chunk_id
                    for chunk_id in all_evidence_ids
                    if chunk_id in {
                        "KU-NET-003:remote-subnet:ar",
                        "KU-NET-003:request-reply-cache:ar",
                    }
                ]

            claims.append(
                {
                    "text": claim_text,
                    "evidenceChunkIds": claim_chunk_ids,
                }
            )

        output = json.dumps(
            {
                "abstain": False,
                "claims": claims,
            },
            ensure_ascii=False,
        )

        return ModelResult(
            text=output,
            model="fake-grounded-provider",
            finish_reason="stop",
        )

    async def ready(self):
        return True


class N504IntegrationTests(unittest.TestCase):

    @classmethod
    def setUpClass(cls):
        cls.retriever = SharedKnowledgeRetriever(RELEASE_DIR)

    def make_payload(self, **overrides):
        base = {
            "language": "en",
            "question": "What does ARP do?",
            "contentVersion": "content-v1",
            "knowledgeBaseReleaseId": RELEASE_ID,
            "courseId": "networking-101",
            "lessonId": "subnetting-lesson",
        }

        base.update(overrides)

        return UnifiedAnswerPreviewRequest.model_validate(base)

    def test_retriever_loads_only_pinned_approved_frozen_release(self):
        self.assertEqual(self.retriever.release_id, RELEASE_ID)
        self.assertEqual(len(self.retriever.chunks), 42)

        self.assertEqual(
            self.retriever.release.manifest["approvalStatus"],
            "approved",
        )

    def test_arp_question_is_retrieved_while_student_is_in_subnetting_lesson(self):
        results = self.retriever.search(
            "What does ARP do?",
            language="en",
            top_k=5,
            course_id="networking-101",
            lesson_id="subnetting-lesson",
        )

        self.assertTrue(results)

        self.assertTrue(
            any(
                item["unitId"] == "KU-NET-003"
                for item in results
            )
        )

        self.assertTrue(
            all(
                item["language"] == "en"
                for item in results
            )
        )

    def test_arabic_arp_question_retrieves_arabic_evidence(self):
        results = self.retriever.search(
            "ما وظيفة بروتوكول ARP؟",
            language="ar",
            top_k=5,
            course_id="networking-101",
            lesson_id="subnetting-lesson",
        )

        self.assertTrue(results)
        self.assertEqual(results[0]["language"], "ar")
        self.assertEqual(results[0]["unitId"], "KU-NET-003")

    def test_generation_evidence_maps_canonical_source_fields_correctly(self):
        result = self.retriever.search(
            "What does ARP do?",
            language="en",
            top_k=5,
        )[0]

        evidence = self.retriever.to_evidence_chunk(result)

        self.assertEqual(
            evidence.source_refs[0].url,
            "https://www.rfc-editor.org/rfc/rfc826",
        )

        self.assertTrue(
            evidence.source_refs[0].review_status.startswith("Verified")
        )

    def test_out_of_scope_http3_quic_query_is_stopped_before_model(self):
        provider = FakeGroundedProvider()

        service = UnifiedTutorOrchestrator(
            self.retriever,
            provider,
        )

        payload = self.make_payload(
            question="Explain HTTP/3 and QUIC stream multiplexing."
        )

        result = asyncio.run(service.preview(payload))

        self.assertEqual(result["status"], "abstained")
        self.assertFalse(result["studentFacingEligible"])
        self.assertEqual(provider.calls, 0)

    def test_wrong_release_abstains_before_retrieval_and_generation(self):
        provider = FakeGroundedProvider()

        service = UnifiedTutorOrchestrator(
            self.retriever,
            provider,
        )

        payload = self.make_payload(
            knowledgeBaseReleaseId="N5-KB-OTHER"
        )

        result = asyncio.run(service.preview(payload))

        self.assertEqual(
            result["reason"],
            "knowledge_base_release_mismatch",
        )

        self.assertEqual(provider.calls, 0)

    def test_unified_orchestration_runs_retrieval_prompt_provider_and_finalizer(self):
        provider = FakeGroundedProvider()

        service = UnifiedTutorOrchestrator(
            self.retriever,
            provider,
        )

        result = asyncio.run(
            service.preview(self.make_payload())
        )

        self.assertEqual(provider.calls, 1)

        self.assertEqual(
            result["status"],
            "heuristic_checks_passed",
        )

        self.assertFalse(result["studentFacingEligible"])

        self.assertEqual(
            result["semanticEntailment"],
            "not_performed",
        )

        self.assertEqual(
            result["retrieval"]["corpus"],
            "shared_networking_kb",
        )

        self.assertEqual(
            result["retrieval"]["courseLessonPolicy"],
            "boost_only_never_filter",
        )

        self.assertEqual(
            result["evidenceGate"]["acceptanceStatus"],
            "pending-independent-heldout-v4",
        )

        self.assertTrue(result["citations"])
        self.assertIn("[S1]", result["answerText"])

    def test_arabic_orchestration_returns_arabic_claim_and_server_citation(self):
        provider = FakeGroundedProvider()

        service = UnifiedTutorOrchestrator(
            self.retriever,
            provider,
        )

        payload = self.make_payload(
            language="ar",
            question="ما وظيفة بروتوكول ARP؟",
        )

        result = asyncio.run(service.preview(payload))

        self.assertEqual(provider.calls, 1)

        self.assertEqual(
            result["status"],
            "heuristic_checks_passed",
        )

        self.assertFalse(result["studentFacingEligible"])
        self.assertTrue(result["citations"])

        self.assertIn(
            "RFC-0826",
            [
                item["sourceId"]
                for item in result["citations"]
            ],
        )

    def test_multi_intent_orchestration_covers_every_selected_evidence(self):
        provider = FakeGroundedProvider()

        service = UnifiedTutorOrchestrator(
            self.retriever,
            provider,
        )

        question = (
            "جهاز عنوانه 192.168.1.10 وقناع الشبكة "
            "255.255.255.0 يريد إرسال بيانات إلى 8.8.8.8 "
            "عبر البوابة الافتراضية 192.168.1.1. "
            "ما عنوان IP الذي سيبحث الجهاز عن MAC الخاص به "
            "باستخدام ARP؟ ولماذا؟ "
            "وضح أيضًا كيف تُرسل ARP Request وARP Reply، "
            "وما دور ARP Cache."
        )

        payload = self.make_payload(
            language="ar",
            question=question,
        )

        result = asyncio.run(
            service.preview(payload)
        )

        expected_ids = {
            "KU-NET-003:remote-subnet:ar",
            "KU-NET-003:request-reply-cache:ar",
        }

        # Provider must be called exactly once.
        self.assertEqual(provider.calls, 1)

        self.assertEqual(
            result["status"],
            "heuristic_checks_passed",
        )

        # Both independent intents must be covered.
        self.assertEqual(
            result["retrieval"]["intentCount"],
            2,
        )

        self.assertEqual(
            result["retrieval"]["selectedEvidenceCount"],
            2,
        )

        self.assertEqual(
            set(result["retrieval"]["selectedChunkIds"]),
            expected_ids,
        )

        self.assertEqual(
            result["evidenceGate"]["supported_intents"],
            2,
        )

        self.assertEqual(
            result["evidenceGate"]["total_intents"],
            2,
        )

        # Verify that both evidence chunks reached the model.
        prompt_payload = json.loads(
            provider.last_messages[1]["content"].partition("\n")[2]
        )

        prompt_ids = [
            item["chunkId"]
            for item in prompt_payload["evidence"]
        ]

        self.assertEqual(
            set(prompt_ids),
            expected_ids,
        )

        # Every evidence chunk should produce its own claim.
        self.assertEqual(
            len(result["claims"]),
            2,
        )

        covered_ids = {
            chunk_id
            for claim in result["claims"]
            for chunk_id in claim["evidenceChunkIds"]
        }

        self.assertEqual(
            covered_ids,
            expected_ids,
        )

        # Verify that the dynamic JSON Schema allows exactly
        # the selected evidence IDs.
        schema_ids = (
            provider.last_response_format["json_schema"]["schema"]
            ["properties"]["claims"]["items"]["properties"]
            ["evidenceChunkIds"]["items"]["enum"]
        )

        self.assertEqual(
            set(schema_ids),
            expected_ids,
        )

        # Student-facing output must remain disabled.
        self.assertFalse(result["studentFacingEligible"])

        self.assertEqual(
            result["semanticEntailment"],
            "not_performed",
        )

    def test_multi_intent_partial_coverage_abstains_before_model(self):
        provider = FakeGroundedProvider()

        service = UnifiedTutorOrchestrator(
            self.retriever,
            provider,
        )

        question = (
            "What does ARP do? "
            "Also explain HTTP/3 and QUIC stream multiplexing."
        )

        payload = self.make_payload(question=question)

        result = asyncio.run(
            service.preview(payload)
        )

        # The supported ARP intent must not compensate
        # for the unsupported HTTP/3 and QUIC intent.
        self.assertEqual(
            result["status"],
            "abstained",
        )

        self.assertFalse(
            result["studentFacingEligible"]
        )

        # No model generation is allowed for partial coverage.
        self.assertEqual(
            provider.calls,
            0,
        )

        self.assertEqual(
            result["evidenceGate"]["decision"],
            "ABSTAIN_PARTIAL_INTENT_COVERAGE",
        )

        self.assertEqual(
            result["evidenceGate"]["total_intents"],
            2,
        )

        self.assertEqual(
            result["evidenceGate"]["supported_intents"],
            1,
        )

    def test_frontend_mode_fields_are_not_accepted_by_preview_contract(self):
        with self.assertRaises(Exception):
            self.make_payload(
                uiMode="course",
                displayLabel="Course Tutor",
            )

    def test_lesson_context_requires_course_context(self):
        with self.assertRaises(Exception):
            self.make_payload(
                courseId=None,
                lessonId="subnetting-lesson",
            )


if __name__ == "__main__":
    unittest.main(verbosity=2)