"""Measured retrieval evaluation for the 22-domain curated networking knowledge base.

Runs every query in ``eval/retrieval_queries.json`` against a fresh SQLite/FTS5
database built from ``knowledge_sources/networking`` (Markdown sections +
bilingual glossary query expansion), without calling an LLM. Results are scored
for the expected domain and expected keyword evidence, separately for Arabic
and English, and written to ``eval/retrieval_report.json``.

Usage (from ``networking-fundamentals/ai_service``):

    python scripts/evaluate_retrieval.py
"""
from __future__ import annotations

import json
import sys
import tempfile
from collections import defaultdict
from datetime import datetime, timezone
from pathlib import Path
from typing import Any

SERVICE_ROOT = Path(__file__).resolve().parents[1]
if str(SERVICE_ROOT) not in sys.path:
    sys.path.insert(0, str(SERVICE_ROOT))

from rag.db import Database  # noqa: E402
from rag.knowledge import KnowledgeIndex  # noqa: E402

QUERIES_PATH = SERVICE_ROOT / "eval" / "retrieval_queries.json"
KB_ROOT = SERVICE_ROOT / "knowledge_sources" / "networking"
REPORT_PATH = SERVICE_ROOT / "eval" / "retrieval_report.json"


def _keyword_hit(text: str, keywords: list[str]) -> list[str]:
    lowered = text.casefold()
    return [keyword for keyword in keywords if keyword.casefold() in lowered]


def _result_record(chunk: Any) -> dict[str, Any]:
    metadata = chunk.metadata
    return {
        "sourceRef": metadata.get("sourceRef") or chunk.source_id,
        "domainId": metadata.get("domainId"),
        "sectionTitle": metadata.get("sectionTitle") or chunk.title,
        "score": round(float(chunk.score), 4),
    }


def _aggregate(rows: list[dict[str, Any]]) -> dict[str, Any]:
    total = len(rows)
    if total == 0:
        return {"count": 0, "domainAt1": 0.0, "domainAt4": 0.0, "evidenceAt1": 0.0, "evidenceAt4": 0.0}
    return {
        "count": total,
        "domainAt1": round(sum(1 for row in rows if row["domainHitAt1"]) / total * 100, 2),
        "domainAt4": round(sum(1 for row in rows if row["domainHitAt4"]) / total * 100, 2),
        "evidenceAt1": round(sum(1 for row in rows if row["evidenceHitAt1"]) / total * 100, 2),
        "evidenceAt4": round(sum(1 for row in rows if row["evidenceHitAt4"]) / total * 100, 2),
    }


def main() -> int:
    corpus = json.loads(QUERIES_PATH.read_text(encoding="utf-8"))
    queries = corpus["queries"]
    if len(queries) < 88:
        raise SystemExit(f"Expected at least 88 retrieval queries, found {len(queries)}")
    languages = sorted({query["language"] for query in queries})
    if languages != ["ar", "en"]:
        raise SystemExit(f"Expected only ar/en queries, found {languages}")

    temp_dir = tempfile.TemporaryDirectory(prefix="networking-retrieval-eval-")
    try:
        db = Database(Path(temp_dir.name) / "retrieval.db")
        db.migrate()
        index = KnowledgeIndex(db)
        glossary_count = index.index_glossary(KB_ROOT / "glossary.json")
        section_count = index.index_curated_knowledge_dir(KB_ROOT)
        chunk_rows = db.query_all("SELECT COUNT(*) AS n FROM document_chunks WHERE source_type = 'curated_reference'")
        chunk_count = int(chunk_rows[0]["n"]) if chunk_rows else 0

        rows: list[dict[str, Any]] = []
        for query in queries:
            results = index.search(query["question"], limit=4)
            records = [_result_record(chunk) for chunk in results]
            expected_domain = query["domainId"]
            keywords = list(query.get("expectedKeywords") or [])
            domain_hit_at1 = bool(records) and records[0]["domainId"] == expected_domain
            domain_hit_at4 = any(record["domainId"] == expected_domain for record in records)
            # Evidence checks use the actual retrieved section text, not the result
            # summary record, so a keyword hit is grounded in what was retrieved.
            top1_chunk = results[0] if results else None
            if top1_chunk is not None:
                top1_text = f"{top1_chunk.title}\n{top1_chunk.content}"
                evidence_at1 = top1_chunk.metadata.get("domainId") == expected_domain and bool(_keyword_hit(top1_text, keywords))
            else:
                evidence_at1 = False
            combined_expected = []
            for chunk in results:
                if chunk.metadata.get("domainId") == expected_domain:
                    combined_expected.append(f"{chunk.title}\n{chunk.content}")
            evidence_at4 = bool(combined_expected) and bool(_keyword_hit("\n".join(combined_expected), keywords))
            rows.append({
                "id": query["id"],
                "domainId": expected_domain,
                "language": query["language"],
                "question": query["question"],
                "expectedKeywords": keywords,
                "results": records,
                "domainHitAt1": domain_hit_at1,
                "domainHitAt4": domain_hit_at4,
                "evidenceHitAt1": evidence_at1,
                "evidenceHitAt4": evidence_at4,
            })

        by_language = {
            language: _aggregate([row for row in rows if row["language"] == language])
            for language in ("ar", "en")
        }
        overall = _aggregate(rows)
        by_domain: dict[str, dict[str, Any]] = {}
        grouped: dict[int, list[dict[str, Any]]] = defaultdict(list)
        for row in rows:
            grouped[int(row["domainId"][:2])].append(row)
        for domain_number in sorted(grouped):
            domain_rows = grouped[domain_number]
            by_domain[domain_rows[0]["domainId"]] = {
                **_aggregate(domain_rows),
                "byLanguage": {
                    language: _aggregate([row for row in domain_rows if row["language"] == language])
                    for language in ("ar", "en")
                },
            }

        failures = [row for row in rows if not (row["domainHitAt1"] and row["evidenceHitAt4"])]
        report = {
            "schemaVersion": 1,
            "evaluation": "retrieval-v1",
            "generatedAt": datetime.now(timezone.utc).isoformat().replace("+00:00", "Z"),
            "corpusFile": "eval/retrieval_queries.json",
            "knowledgeBase": {
                "domains": 22,
                "indexedSections": section_count,
                "indexedChunks": chunk_count,
                "glossaryEntries": glossary_count,
                "database": "SQLite FTS5 (bm25), fresh temporary database",
                "llmUsed": False,
            },
            "scoring": {
                "domainAt1": "share of queries whose top-1 result comes from the expected domain",
                "domainAt4": "share of queries with at least one top-4 result from the expected domain",
                "evidenceAt1": "share of queries whose top-1 result is in the expected domain and contains at least one expected keyword",
                "evidenceAt4": "share of queries with an expected-domain result in the top 4 whose text contains at least one expected keyword",
                "note": "Keywords are hand-written checks for expected concept evidence, not full semantic grading. Raw per-query results are included below for human review.",
            },
            "overall": overall,
            "byLanguage": by_language,
            "byDomain": by_domain,
            "failureCount": len(failures),
            "failures": [
                {
                    "id": row["id"],
                    "domainId": row["domainId"],
                    "language": row["language"],
                    "question": row["question"],
                    "domainHitAt1": row["domainHitAt1"],
                    "domainHitAt4": row["domainHitAt4"],
                    "evidenceHitAt1": row["evidenceHitAt1"],
                    "evidenceHitAt4": row["evidenceHitAt4"],
                    "results": row["results"],
                }
                for row in failures
            ],
            "queries": rows,
        }
        REPORT_PATH.write_text(json.dumps(report, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    finally:
        temp_dir.cleanup()

    print(f"Queries: {overall['count']} (en={by_language['en']['count']}, ar={by_language['ar']['count']})")
    for label, stats in (("overall", overall), ("en", by_language["en"]), ("ar", by_language["ar"])):
        print(
            f"{label:7s} domain@1={stats['domainAt1']:.2f}% domain@4={stats['domainAt4']:.2f}% "
            f"evidence@1={stats['evidenceAt1']:.2f}% evidence@4={stats['evidenceAt4']:.2f}%"
        )
    print(f"Section-level queries needing review: {len(failures)}")
    print(f"Wrote {REPORT_PATH}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
