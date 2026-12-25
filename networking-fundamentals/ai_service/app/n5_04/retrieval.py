from __future__ import annotations

from pathlib import Path
from typing import Any

from app.n5_04.vendor.engine.n5_knowledge_ingestion_v2 import (
    BM25Index,
    build_chunks,
    load_release,
)
from app.n5_04.vendor.n5_evidence_sufficiency_gate_v2 import (
    DECISION_FOUND,
    decide_evidence_sufficiency,
    normalize_document_frequency,
)
from app.schemas import EvidenceChunk, SourceReference


ENGINE_VERSION = "BM25-v2.0.0"
GATE_POLICY_VERSION = "Evidence-Gate-v2.1-dev-unapproved"
GATE_ACCEPTANCE_STATUS = "pending-independent-heldout-v4"


class SharedKnowledgeRetriever:
    """Loads one approved frozen KB and searches it without lesson hard filters."""

    def __init__(self, release_dir: str | Path):
        self.release = load_release(release_dir, verify_checksums=True)
        self.release_id = str(self.release.manifest["releaseId"])
        self.chunks = build_chunks(self.release)
        self.index = BM25Index(self.chunks)

    def search(
        self,
        query: str,
        *,
        language: str,
        top_k: int = 5,
        course_id: str | None = None,
        lesson_id: str | None = None,
    ) -> list[dict[str, Any]]:
        # The underlying v2 engine filters by answer language only. Course/lesson
        # metadata affects score through additive context boosts; it never filters.
        return self.index.search(
            query,
            language=language,
            top_k=top_k,
            course_id=course_id,
            lesson_id=lesson_id,
        )

    def evidence_decision(
        self,
        query: str,
        candidates: list[dict[str, Any]],
        *,
        language: str,
    ):
        return decide_evidence_sufficiency(
            query,
            candidates,
            expected_language=language,
            expected_release_id=self.release_id,
            term_document_frequency=normalize_document_frequency(self.index.df),
            corpus_size=len(self.index.chunks),
        )

    @staticmethod
    def to_evidence_chunk(candidate: dict[str, Any]) -> EvidenceChunk:
        """Translate the frozen retrieval schema into the N5-03/N5-04 API schema.

        The source registry calls these fields canonicalUrl/relevantScope. The
        generation schema uses url/relevantSections; this is an explicit mapping.
        """
        refs = []
        for ref in candidate.get("sourceRefs", []):
            refs.append(
                SourceReference(
                    source_id=ref["sourceId"],
                    title=ref["title"],
                    url=ref["canonicalUrl"],
                    relevant_sections=ref.get("relevantScope", ""),
                    review_status=ref["reviewStatus"],
                )
            )
        return EvidenceChunk(
            chunk_id=candidate["chunkId"],
            unit_id=candidate["unitId"],
            section_id=candidate["sectionId"],
            language=candidate["language"],
            release_id=candidate["releaseId"],
            approval_status=candidate["approvalStatus"],
            heading=candidate["heading"],
            body=candidate["body"],
            source_refs=refs,
        )
