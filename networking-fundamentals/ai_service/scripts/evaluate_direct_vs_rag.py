"""Real local Qwen3 direct-vs-RAG bilingual comparison.

Requires one local ``llama-server`` listening on ``127.0.0.1:8088`` with the
Qwen3 GGUF model. Runs every concept pair in ``eval/direct_vs_rag_pairs.json``
in English and Arabic twice:

* ``direct``: Qwen3 answers from general knowledge with no retrieved context.
* ``rag``: Qwen3 answers through ``RagService`` with SQLite/FTS5 retrieval from
  the 22-domain curated knowledge base and section-level citations.

Raw answers, citations, timings, and lexical key-point checks are written to
``eval/direct_vs_rag_report.json`` for human review. Scores are separated by
Arabic and English and are lexical indicators, not semantic grading.

Usage (from ``networking-fundamentals/ai_service``):

    python scripts/evaluate_direct_vs_rag.py --base-url http://127.0.0.1:8088 --model Qwen3-0.6B-Q4_K_M.gguf
"""
from __future__ import annotations

import argparse
import json
import os
import sys
import tempfile
import time
from datetime import datetime, timezone
from pathlib import Path
from typing import Any

SERVICE_ROOT = Path(__file__).resolve().parents[1]
if str(SERVICE_ROOT) not in sys.path:
    sys.path.insert(0, str(SERVICE_ROOT))

from rag.llm import LlamaCppServerAdapter  # noqa: E402
from rag.service import RagConfig, RagService  # noqa: E402

PAIRS_PATH = SERVICE_ROOT / "eval" / "direct_vs_rag_pairs.json"
REPORT_PATH = SERVICE_ROOT / "eval" / "direct_vs_rag_report.json"
KB_ROOT = SERVICE_ROOT / "knowledge_sources" / "networking"
SNAPSHOT_PATH = SERVICE_ROOT / ".local" / "ai-sections-v004.json"
DEFAULT_MODEL = "Qwen3-0.6B-Q4_K_M.gguf"
DEFAULT_BASE_URL = "http://127.0.0.1:8088"
USER_UID = "eval-direct-vs-rag"
LANGUAGES = ("en", "ar")


def _script_stats(text: str) -> dict[str, int]:
    arabic = sum(1 for char in text if "\u0600" <= char <= "\u06ff")
    latin = sum(1 for char in text if ("a" <= char.lower() <= "z"))
    return {"arabicChars": arabic, "latinChars": latin}


def _score_key_points(answer: str, key_points: list[dict[str, Any]], language: str) -> dict[str, Any]:
    lowered = answer.casefold()
    matched: list[str] = []
    missed: list[str] = []
    for point in key_points:
        variants = [str(item).casefold() for item in point.get(language, [])]
        if any(variant and variant in lowered for variant in variants):
            matched.append(point["label"])
        else:
            missed.append(point["label"])
    total = len(key_points)
    coverage = round(len(matched) / total * 100, 2) if total else 0.0
    return {
        "keyPointCoverage": coverage,
        "matchedKeyPoints": matched,
        "missedKeyPoints": missed,
        "allKeyPointsMatched": total > 0 and len(matched) == total,
    }


def _record_response(
    *,
    answer: str,
    key_points: list[dict[str, Any]],
    language: str,
    latency_s: float,
    model: str,
    grounded: bool,
    used_fallback: bool,
    warning: str | None,
    citations: list[dict[str, Any]],
    expected_domain: str,
    qwen_model_names: set[str],
) -> dict[str, Any]:
    score = _score_key_points(answer, key_points, language)
    citation_records = []
    for citation in citations:
        metadata = citation.get("metadata") or {}
        citation_records.append({
            "sourceRef": citation.get("sourceId"),
            "sourceType": citation.get("sourceType"),
            "title": citation.get("title"),
            "domainId": metadata.get("domainId"),
            "sectionTitle": metadata.get("sectionTitle"),
            "score": round(float(citation["score"]), 4) if citation.get("score") is not None else None,
        })
    top_domain = citation_records[0].get("domainId") if citation_records else None
    return {
        "answer": answer,
        "model": model,
        "qwenResponse": model in qwen_model_names,
        "grounded": grounded,
        "usedFallback": used_fallback,
        "warning": warning,
        "latencySeconds": round(latency_s, 3),
        **score,
        "scriptStats": _script_stats(answer),
        "citations": citation_records,
        "citationCount": len(citation_records),
        "citationDomainMatch": any(record.get("domainId") == expected_domain for record in citation_records),
        "topCitationDomainId": top_domain,
    }


def _aggregate(pair_rows: list[dict[str, Any]], language: str, mode: str) -> dict[str, Any]:
    entries = [row["results"][language][mode] for row in pair_rows]
    count = len(entries)
    if not count:
        return {"count": 0}
    summary: dict[str, Any] = {
        "count": count,
        "meanKeyPointCoverage": round(sum(item["keyPointCoverage"] for item in entries) / count, 2),
        "fullKeyPointMatchRate": round(sum(1 for item in entries if item["allKeyPointsMatched"]) / count * 100, 2),
        "meanLatencySeconds": round(sum(item["latencySeconds"] for item in entries) / count, 3),
        "qwenResponseCount": sum(1 for item in entries if item["qwenResponse"]),
        "expectedScriptCount": sum(
            1
            for item in entries
            if (language == "ar" and item["scriptStats"]["arabicChars"] >= 10)
            or (language == "en" and item["scriptStats"]["latinChars"] >= 20)
        ),
    }
    if mode == "rag":
        summary.update({
            "groundedCount": sum(1 for item in entries if item["grounded"]),
            "citationPresentCount": sum(1 for item in entries if item["citationCount"] > 0),
            "citationDomainMatchCount": sum(1 for item in entries if item["citationDomainMatch"]),
        })
    return summary


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--base-url", default=os.environ.get("LOCAL_LLM_URL") or DEFAULT_BASE_URL)
    parser.add_argument("--model", default=os.environ.get("LOCAL_LLM_MODEL") or DEFAULT_MODEL)
    parser.add_argument("--output", default=str(REPORT_PATH))
    args = parser.parse_args()

    pairs_doc = json.loads(PAIRS_PATH.read_text(encoding="utf-8"))
    pairs = pairs_doc["pairs"]
    if len(pairs) < 12:
        raise SystemExit(f"Expected at least 12 bilingual concept pairs, found {len(pairs)}")
    concept_ids = [pair["conceptId"] for pair in pairs]
    if len(concept_ids) != len(set(concept_ids)):
        raise SystemExit("Duplicate conceptId values in direct-vs-RAG pairs")

    adapter = LlamaCppServerAdapter(base_url=args.base_url, model=args.model)
    if not adapter.is_available():
        raise SystemExit(f"Local llama.cpp server is not available at {args.base_url}")

    temp_dir = tempfile.TemporaryDirectory(prefix="networking-direct-vs-rag-")
    started_at = datetime.now(timezone.utc).isoformat().replace("+00:00", "Z")
    try:
        config = RagConfig(
            db_path=Path(temp_dir.name) / "direct_vs_rag.db",
            snapshot_path=SNAPSHOT_PATH,
            required_content_version="v004",
            curated_dir=KB_ROOT,
        )
        service = RagService(config, adapter=adapter)
        service.initialize()
        qwen_model_names = {adapter.name, adapter.model}

        pair_rows: list[dict[str, Any]] = []
        for pair in pairs:
            concept_id = pair["conceptId"]
            domain_id = pair["domainId"]
            row: dict[str, Any] = {
                "conceptId": concept_id,
                "domainId": domain_id,
                "questions": pair["questions"],
                "keyPoints": [point["label"] for point in pair["keyPoints"]],
                "results": {},
            }
            for language in LANGUAGES:
                question = pair["questions"][language]
                start = time.perf_counter()
                direct = adapter.generate_direct(question=question, language=language)
                direct_latency = time.perf_counter() - start

                start = time.perf_counter()
                rag_result = service.answer_question(
                    user_uid=USER_UID,
                    question=question,
                    language=language,
                    mode="general",
                )
                rag_latency = time.perf_counter() - start

                row["results"][language] = {
                    "direct": _record_response(
                        answer=direct.text,
                        key_points=pair["keyPoints"],
                        language=language,
                        latency_s=direct_latency,
                        model=direct.model,
                        grounded=direct.grounded,
                        used_fallback=direct.used_fallback,
                        warning=direct.warning,
                        citations=[],
                        expected_domain=domain_id,
                        qwen_model_names=qwen_model_names,
                    ),
                    "rag": _record_response(
                        answer=rag_result["answer"],
                        key_points=pair["keyPoints"],
                        language=language,
                        latency_s=rag_latency,
                        model=rag_result["model"],
                        grounded=bool(rag_result["grounded"]),
                        used_fallback=rag_result["model"] not in qwen_model_names,
                        warning=rag_result.get("warning"),
                        citations=rag_result.get("citations") or [],
                        expected_domain=domain_id,
                        qwen_model_names=qwen_model_names,
                    ),
                }
                print(
                    f"{concept_id:38s} {language} direct={row['results'][language]['direct']['keyPointCoverage']:6.2f}% "
                    f"rag={row['results'][language]['rag']['keyPointCoverage']:6.2f}% "
                    f"ragCitations={row['results'][language]['rag']['citationCount']}",
                    flush=True,
                )
            pair_rows.append(row)

        by_language: dict[str, Any] = {}
        for language in LANGUAGES:
            direct_summary = _aggregate(pair_rows, language, "direct")
            rag_summary = _aggregate(pair_rows, language, "rag")
            by_language[language] = {
                "direct": direct_summary,
                "rag": rag_summary,
                "ragMinusDirectKeyPointCoverage": round(
                    rag_summary["meanKeyPointCoverage"] - direct_summary["meanKeyPointCoverage"], 2
                ),
            }

        overall_direct = {
            key: round(
                sum(by_language[language]["direct"][key] for language in LANGUAGES) / len(LANGUAGES), 2
            )
            for key in ("meanKeyPointCoverage", "fullKeyPointMatchRate", "meanLatencySeconds")
        }
        overall_direct["count"] = sum(by_language[language]["direct"]["count"] for language in LANGUAGES)
        overall_direct["qwenResponseCount"] = sum(
            by_language[language]["direct"]["qwenResponseCount"] for language in LANGUAGES
        )
        overall_rag = {
            "meanKeyPointCoverage": round(
                sum(by_language[language]["rag"]["meanKeyPointCoverage"] for language in LANGUAGES) / len(LANGUAGES), 2
            ),
            "fullKeyPointMatchRate": round(
                sum(by_language[language]["rag"]["fullKeyPointMatchRate"] for language in LANGUAGES) / len(LANGUAGES), 2
            ),
            "meanLatencySeconds": round(
                sum(by_language[language]["rag"]["meanLatencySeconds"] for language in LANGUAGES) / len(LANGUAGES), 3
            ),
            "count": sum(by_language[language]["rag"]["count"] for language in LANGUAGES),
            "qwenResponseCount": sum(
                by_language[language]["rag"]["qwenResponseCount"] for language in LANGUAGES
            ),
            "groundedCount": sum(by_language[language]["rag"]["groundedCount"] for language in LANGUAGES),
            "citationPresentCount": sum(
                by_language[language]["rag"]["citationPresentCount"] for language in LANGUAGES
            ),
            "citationDomainMatchCount": sum(
                by_language[language]["rag"]["citationDomainMatchCount"] for language in LANGUAGES
            ),
        }
        overall = {
            "direct": overall_direct,
            "rag": overall_rag,
            "ragMinusDirectKeyPointCoverage": round(
                overall_rag["meanKeyPointCoverage"] - overall_direct["meanKeyPointCoverage"], 2
            ),
        }

        report = {
            "schemaVersion": 1,
            "evaluation": "direct-vs-rag-v1",
            "generatedAt": datetime.now(timezone.utc).isoformat().replace("+00:00", "Z"),
            "startedAt": started_at,
            "pairsFile": "eval/direct_vs_rag_pairs.json",
            "conceptPairCount": len(pairs),
            "queryCountPerMode": len(pairs) * len(LANGUAGES),
            "totalModelCalls": len(pairs) * len(LANGUAGES) * 2,
            "localModel": {
                "server": args.base_url,
                "model": args.model,
                "adapterName": adapter.name,
                "settings": {
                    "temperature": adapter.temperature,
                    "topP": adapter.top_p,
                    "topK": adapter.top_k,
                    "minP": adapter.min_p,
                    "presencePenalty": adapter.presence_penalty,
                    "maxTokens": adapter.max_tokens,
                    "chatTemplateKwargs": dict(adapter.chat_template_kwargs),
                },
                "rawAnswersIncluded": True,
            },
            "rag": {
                "database": "fresh temporary SQLite FTS5 database",
                "curatedDomains": 22,
                "curatedDir": "knowledge_sources/networking",
                "citationsAreSeparateFromAnswerText": True,
            },
            "scoring": {
                "method": "Hand-written lexical key-point variants checked case-insensitively against each raw answer. Scores are separated for English and Arabic.",
                "coverageFormula": "matched key points / total key points * 100, averaged across concept pairs per language and mode",
                "limitation": "Lexical checks can miss paraphrases and can match incidental mentions. Raw direct answers, RAG answers, citations, and timings are included for human review; these scores are not expert semantic grading.",
            },
            "overall": overall,
            "byLanguage": by_language,
            "pairs": pair_rows,
        }

        output_path = Path(args.output)
        output_path.write_bytes((json.dumps(report, ensure_ascii=False, indent=2) + "\n").encode("utf-8"))
    finally:
        temp_dir.cleanup()

    print(f"Concept pairs: {len(pairs)}; languages: {len(LANGUAGES)}; model calls: {len(pairs) * len(LANGUAGES) * 2}")
    for language in LANGUAGES:
        summary = by_language[language]
        print(
            f"{language}: direct mean key-point coverage={summary['direct']['meanKeyPointCoverage']:.2f}% "
            f"rag={summary['rag']['meanKeyPointCoverage']:.2f}% "
            f"delta={summary['ragMinusDirectKeyPointCoverage']:+.2f}pp "
            f"rag citations present={summary['rag']['citationPresentCount']}/{summary['rag']['count']} "
            f"rag domain match={summary['rag']['citationDomainMatchCount']}/{summary['rag']['count']}"
        )
    non_qwen = [
        f"{row['conceptId']}:{language}"
        for row in pair_rows
        for language in LANGUAGES
        if not row["results"][language]["rag"]["qwenResponse"]
    ]
    print(f"Wrote {args.output}")
    if non_qwen:
        print("RAG responses not produced by Qwen3 (fallback detected): " + ", ".join(non_qwen))
        return 1
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
