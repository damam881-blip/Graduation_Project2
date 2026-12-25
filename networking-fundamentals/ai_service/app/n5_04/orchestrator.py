from __future__ import annotations

from typing import Any

from pydantic import (
    BaseModel,
    ConfigDict,
    Field,
    field_validator,
    model_validator,
)

from app.n5_04.finalizer import finalize_generation_output

from app.n5_04.intent_splitter import (
    IntentSplitError,
    split_question_into_intents,
)

from app.n5_04.prompts import (
    build_n5_04_messages,
    build_n5_04_response_format,
)

from app.n5_04.retrieval import (
    ENGINE_VERSION,
    GATE_ACCEPTANCE_STATUS,
    GATE_POLICY_VERSION,
    SharedKnowledgeRetriever,
)

from app.n5_04.vendor.n5_evidence_sufficiency_gate_v2 import (
    DECISION_FOUND,
    decide_multi_intent_sufficiency,
    normalize_document_frequency,
)

from app.providers.base import ModelProvider
from app.schemas import GenerateDraftRequest


class UnifiedAnswerPreviewRequest(BaseModel):
    """Internal dev request. UI General/Course labels are intentionally absent."""

    model_config = ConfigDict(
        extra="forbid",
        populate_by_name=True,
    )

    language: str = Field(pattern=r"^(en|ar)$")
    question: str = Field(min_length=1, max_length=4000)

    content_version: str = Field(
        alias="contentVersion",
        min_length=1,
        max_length=80,
    )

    knowledge_base_release_id: str = Field(
        alias="knowledgeBaseReleaseId",
        min_length=1,
        max_length=160,
    )

    course_id: str | None = Field(
        default=None,
        alias="courseId",
        max_length=120,
    )

    lesson_id: str | None = Field(
        default=None,
        alias="lessonId",
        max_length=120,
    )

    @field_validator("question")
    @classmethod
    def non_blank_question(cls, value: str) -> str:
        if not value.strip():
            raise ValueError("question cannot be blank")

        return value.strip()

    @model_validator(mode="after")
    def validate_context(self):
        if self.lesson_id and not self.course_id:
            raise ValueError(
                "courseId is required when lessonId is provided"
            )

        return self


class UnifiedTutorOrchestrator:
    """Development-only retrieval → evidence gates → local model → finalizer."""

    def __init__(
        self,
        retriever: SharedKnowledgeRetriever,
        provider: ModelProvider,
        *,
        max_tokens: int = 512,
        temperature: float = 0.2,
        top_k: int = 5,
    ):
        if not 1 <= top_k <= 5:
            raise ValueError("top_k must be between 1 and 5")

        self.retriever = retriever
        self.provider = provider
        self.max_tokens = max_tokens
        self.temperature = temperature
        self.top_k = top_k

    @staticmethod
    def _abstention(
        language: str,
        reason: str,
    ) -> dict[str, Any]:

        if language == "ar":
            answer = (
                "لا أستطيع الإجابة عن السؤال بثقة اعتمادًا على "
                "المواد المعتمدة المتاحة حاليًا. "
                "جرّب السؤال عن موضوع مغطّى في المحتوى."
            )
        else:
            answer = (
                "I cannot answer this confidently from the approved "
                "materials currently available. "
                "Try asking about a topic covered in the learning content."
            )

        return {
            "status": "abstained",
            "reason": reason,
            "answerText": answer,
            "claims": [],
            "citations": [],
            "studentFacingEligible": False,
            "semanticEntailment": "not_performed",
        }

    def _search_intent(
        self,
        intent: str,
        payload: UnifiedAnswerPreviewRequest,
    ) -> list[dict[str, Any]]:

        return self.retriever.search(
            intent,
            language=payload.language,
            top_k=self.top_k,
            course_id=payload.course_id,
            lesson_id=payload.lesson_id,
        )

    def _select_verified_candidate(
        self,
        intent: str,
        candidates: list[dict[str, Any]],
        language: str,
    ) -> tuple[Any, dict[str, Any] | None]:

        gate = self.retriever.evidence_decision(
            intent,
            candidates,
            language=language,
        )

        if (
            gate.decision != DECISION_FOUND
            or not gate.candidate_chunk_id
        ):
            return gate, None

        selected = next(
            (
                item
                for item in candidates
                if item["chunkId"] == gate.candidate_chunk_id
            ),
            None,
        )

        return gate, selected

    @staticmethod
    def _intent_metadata(
        records: list[dict[str, Any]],
    ) -> list[dict[str, Any]]:

        output = []

        for index, record in enumerate(records, start=1):
            selected = record["selected"]

            output.append(
                {
                    "intentIndex": index,
                    "intentText": record["intent"],
                    "candidateCount": len(record["candidates"]),
                    "selectedChunkId": (
                        selected["chunkId"] if selected else None
                    ),
                    "gate": record["gate"].to_dict(),
                }
            )

        return output

    async def preview(
        self,
        payload: UnifiedAnswerPreviewRequest,
    ) -> dict[str, Any]:

        # --------------------------------------------------
        # 1. Validate the pinned knowledge base release.
        # --------------------------------------------------

        if (
            payload.knowledge_base_release_id
            != self.retriever.release_id
        ):
            return self._abstention(
                payload.language,
                "knowledge_base_release_mismatch",
            )

        # --------------------------------------------------
        # 2. Decompose the original question conservatively.
        # --------------------------------------------------

        try:
            intents = split_question_into_intents(
                payload.question
            )

        except IntentSplitError:
            result = self._abstention(
                payload.language,
                "intent_decomposition_rejected",
            )

            result["retrieval"] = {
                "corpus": "shared_networking_kb",
                "engineVersion": ENGINE_VERSION,
                "intentCount": None,
                "courseLessonPolicy": "boost_only_never_filter",
            }

            return result

        # --------------------------------------------------
        # 3. Single-intent flow.
        # Preserve the existing behavior for simple questions.
        # --------------------------------------------------

        if len(intents) == 1:

            intent = intents[0]

            candidates = self._search_intent(
                intent,
                payload,
            )

            if not candidates:
                result = self._abstention(
                    payload.language,
                    "no_retrieval_candidates",
                )

                result["retrieval"] = {
                    "corpus": "shared_networking_kb",
                    "engineVersion": ENGINE_VERSION,
                    "candidateCount": 0,
                    "intentCount": 1,
                    "courseLessonPolicy": "boost_only_never_filter",
                }

                return result

            gate, selected = self._select_verified_candidate(
                intent,
                candidates,
                payload.language,
            )

            if selected is None:
                result = self._abstention(
                    payload.language,
                    gate.reason,
                )

                result["evidenceGate"] = {
                    **gate.to_dict(),
                    "policyVersion": GATE_POLICY_VERSION,
                    "acceptanceStatus": GATE_ACCEPTANCE_STATUS,
                }

                result["retrieval"] = {
                    "corpus": "shared_networking_kb",
                    "engineVersion": ENGINE_VERSION,
                    "candidateCount": len(candidates),
                    "intentCount": 1,
                    "courseLessonPolicy": "boost_only_never_filter",
                }

                return result

            selected_candidates = [selected]

            evidence_gate_metadata = {
                **gate.to_dict(),
                "policyVersion": GATE_POLICY_VERSION,
                "acceptanceStatus": GATE_ACCEPTANCE_STATUS,
            }

            intent_metadata = [
                {
                    "intentIndex": 1,
                    "intentText": intent,
                    "candidateCount": len(candidates),
                    "selectedChunkId": selected["chunkId"],
                    "gate": gate.to_dict(),
                }
            ]

            total_candidate_count = len(candidates)

        # --------------------------------------------------
        # 4. Multi-intent flow.
        # Every intent must have independently verified evidence.
        # --------------------------------------------------

        else:

            records: list[dict[str, Any]] = []

            for intent in intents:

                candidates = self._search_intent(
                    intent,
                    payload,
                )

                gate, selected = self._select_verified_candidate(
                    intent,
                    candidates,
                    payload.language,
                )

                records.append(
                    {
                        "intent": intent,
                        "candidates": candidates,
                        "gate": gate,
                        "selected": selected,
                    }
                )

            # Supply only candidates that passed the real,
            # original-intent Gate. An unsupported intent gets
            # an empty candidate set and causes abstention.
            verified_candidate_sets = [
                [record["selected"]]
                if record["selected"] is not None
                else []
                for record in records
            ]

            multi_gate = decide_multi_intent_sufficiency(
                verified_candidate_sets,
                expected_language=payload.language,
                expected_release_id=self.retriever.release_id,
                term_document_frequency=normalize_document_frequency(
                    self.retriever.index.df
                ),
                corpus_size=len(self.retriever.index.chunks),
            )

            all_single_gates_passed = all(
                record["selected"] is not None
                and record["gate"].decision == DECISION_FOUND
                for record in records
            )

            all_intents_covered = (
                multi_gate.decision == DECISION_FOUND
                and multi_gate.supported_intents
                == multi_gate.total_intents
                and all_single_gates_passed
            )

            intent_metadata = self._intent_metadata(records)

            total_candidate_count = sum(
                len(record["candidates"])
                for record in records
            )

            if not all_intents_covered:

                result = self._abstention(
                    payload.language,
                    multi_gate.reason,
                )

                result["evidenceGate"] = {
                    **multi_gate.to_dict(),
                    "perIntentDecisions": intent_metadata,
                    "policyVersion": GATE_POLICY_VERSION,
                    "acceptanceStatus": GATE_ACCEPTANCE_STATUS,
                }

                result["retrieval"] = {
                    "corpus": "shared_networking_kb",
                    "engineVersion": ENGINE_VERSION,
                    "candidateCount": total_candidate_count,
                    "intentCount": len(intents),
                    "courseLessonPolicy": "boost_only_never_filter",
                }

                return result

            selected_candidates = [
                record["selected"]
                for record in records
            ]

            evidence_gate_metadata = {
                **multi_gate.to_dict(),
                "perIntentDecisions": intent_metadata,
                "policyVersion": GATE_POLICY_VERSION,
                "acceptanceStatus": GATE_ACCEPTANCE_STATUS,
            }

        # --------------------------------------------------
        # 5. Deduplicate evidence chunks.
        # --------------------------------------------------

        unique_candidates: list[dict[str, Any]] = []
        seen_chunk_ids: set[str] = set()

        for candidate in selected_candidates:

            chunk_id = candidate["chunkId"]

            if chunk_id in seen_chunk_ids:
                continue

            seen_chunk_ids.add(chunk_id)
            unique_candidates.append(candidate)

        if not unique_candidates or len(unique_candidates) > 5:
            return self._abstention(
                payload.language,
                "invalid_selected_evidence_budget",
            )

        evidence = [
            self.retriever.to_evidence_chunk(candidate)
            for candidate in unique_candidates
        ]

        primary_selected = unique_candidates[0]

        # --------------------------------------------------
        # 6. Keep the original question intact for generation.
        # The split intents are used for retrieval only.
        # --------------------------------------------------

        generation_request = GenerateDraftRequest(
            language=payload.language,
            question=payload.question,
            content_version=payload.content_version,
            knowledge_base_release_id=payload.knowledge_base_release_id,
            course_id=payload.course_id,
            lesson_id=payload.lesson_id,
            evidence=evidence,
        )

        messages = build_n5_04_messages(
            generation_request
        )

        response_format = build_n5_04_response_format(
            generation_request
        )

        # --------------------------------------------------
        # 7. Generate using the local model provider.
        # --------------------------------------------------

        model_result = await self.provider.generate(
            messages,
            max_tokens=self.max_tokens,
            temperature=self.temperature,
            response_format=response_format,
        )

        # --------------------------------------------------
        # 8. Finalize and validate evidence references.
        # --------------------------------------------------

        finalized = finalize_generation_output(
            generation_request,
            model_result.text,
        )

        # --------------------------------------------------
        # 9. Return development-only preview metadata.
        # --------------------------------------------------

        return {
            **finalized,

            "contentVersion": payload.content_version,
            "knowledgeBaseReleaseId": payload.knowledge_base_release_id,

            "model": model_result.model,
            "finishReason": model_result.finish_reason,

            "evidenceGate": evidence_gate_metadata,

            "retrieval": {
                "corpus": "shared_networking_kb",
                "engineVersion": ENGINE_VERSION,
                "candidateCount": total_candidate_count,
                "intentCount": len(intents),
                "selectedChunkId": primary_selected["chunkId"],
                "selectedChunkIds": [
                    item["chunkId"]
                    for item in unique_candidates
                ],
                "selectedEvidenceCount": len(evidence),
                "intents": intent_metadata,
                "bm25Score": primary_selected["bm25Score"],
                "contextBoost": primary_selected["contextBoost"],
                "contextBoostReasons": primary_selected["contextBoostReasons"],
                "courseLessonPolicy": "boost_only_never_filter",
            },

            # Development-only. Never enable student display here.
            "studentFacingEligible": False,
            "semanticEntailment": "not_performed",
            "integrationStatus": "development_preview_only",
        }