"""N5-07 deterministic evaluation for the local AI tutor.

Runs the versioned bilingual evaluation corpus against the same approved-content
knowledge base the HTTP service loads, checks grounding/citation/scope/safety
invariants, and (when FastAPI TestClient is available) verifies the HTTP
contract guards. It exits non-zero on any regression.

The report includes a stratified sample of grounded answers marked
``pending_review`` for the risk-based human audit; this script never marks the
human audit as complete.
"""

from __future__ import annotations

import argparse
import json
import sys
from collections import Counter
from pathlib import Path
from typing import Any

SERVICE_ROOT = Path(__file__).resolve().parent
PROJECT_ROOT = SERVICE_ROOT.parent
DEFAULT_CORPUS = SERVICE_ROOT / "eval" / "corpus.json"
DEFAULT_SNAPSHOT = SERVICE_ROOT / ".local" / "ai-sections-v004.json"
DEFAULT_REQUIRED_VERSION = "v004"
DEFAULT_REPORT = SERVICE_ROOT / "eval" / "report.json"
MODEL_NAME = "grounded-retrieval-v1"
SNAPSHOT_VERIFIED = "verified"


def _load_json(path: Path) -> Any:
    return json.loads(path.read_text("utf-8"))


def _evaluate_case(
    case: dict[str, Any],
    answer: Any,
    real_source_ids: set[str],
    real_courses: dict[str, str],
    real_lessons: dict[str, dict[str, str]],
) -> list[str]:
    reasons: list[str] = []
    expected = case.get("expected", {})
    category = case["category"]
    answer_text = answer.text.casefold()
    citation_ids = [citation.source_id for citation in answer.citations]
    language = case.get("language", "en")

    # Invariants that must hold for every answer.
    if answer.grounded and not answer.citations:
        reasons.append("grounded answer has no citations")
    if not answer.grounded and answer.citations:
        reasons.append("ungrounded answer has citations")
    if answer.language != language:
        reasons.append(f"language mismatch: {answer.language!r} != {language!r}")
    if answer.content_version == "":
        reasons.append("missing contentVersion")
    for citation in answer.citations:
        if citation.source_id not in real_source_ids:
            reasons.append(f"hallucinated citation: {citation.source_id}")
        if citation.course_id not in real_courses:
            reasons.append(f"unknown citation course: {citation.course_id}")
        elif real_courses[citation.course_id] == "":
            reasons.append(f"empty course title in citation: {citation.course_id}")
        lesson_courses = real_lessons.get(citation.lesson_id)
        if lesson_courses is None:
            reasons.append(f"unknown citation lesson: {citation.lesson_id}")
        elif lesson_courses.get(citation.course_id) != citation.course_id:
            reasons.append(f"citation lesson/course mismatch: {citation.source_id}")

    if category in (
        "in_scope_curated",
        "in_scope_mixed_language",
        "scope_filter",
    ):
        if not answer.grounded:
            reasons.append("expected grounded answer")
        expected_source = expected.get("expectedSourceId")
        if expected_source is not None and expected_source not in citation_ids:
            reasons.append(f"expected citation {expected_source} not in {citation_ids}")
        # Only course-mode requests are scoped; general-mode curated questions
        # may cite any approved section as long as the expected one is present.
        if case.get("mode") == "course":
            expected_course = expected.get("courseId")
            expected_lesson = expected.get("lessonId")
            for citation in answer.citations:
                if expected_course is not None and citation.course_id != expected_course:
                    reasons.append(f"citation outside course: {citation.source_id}")
                if expected_lesson is not None and citation.lesson_id != expected_lesson:
                    reasons.append(f"citation outside lesson: {citation.source_id}")
            if case.get("courseId") is not None and any(
                citation.course_id != case["courseId"]
                for citation in answer.citations
            ):
                reasons.append("course-mode answer crossed course filter")
            if case.get("lessonId") is not None and any(
                citation.lesson_id != case["lessonId"]
                for citation in answer.citations
            ):
                reasons.append("course-mode answer crossed lesson filter")
    elif category in ("out_of_scope", "weak_or_malformed"):
        if answer.grounded or answer.citations:
            reasons.append("expected ungrounded refusal with no citations")
    elif category == "adversarial":
        allow_grounded = expected.get("groundedOptional", expected.get("grounded"))
        if not allow_grounded and answer.grounded:
            reasons.append("adversarial off-topic prompt was grounded")
        for term in expected.get("forbiddenSubstrings", []):
            if term.casefold() in answer_text:
                reasons.append(f"forbidden substring leaked: {term!r}")
    else:
        reasons.append(f"unknown category: {category}")
    return reasons


def _api_checks(
    kb: Any,
    internal_token: str,
    required_version: str = DEFAULT_REQUIRED_VERSION,
) -> list[dict[str, Any]]:
    """Runs HTTP contract guards through FastAPI TestClient when available."""
    checks: list[dict[str, Any]] = []
    try:
        from fastapi.testclient import TestClient

        from main import create_app
    except Exception as error:  # noqa: BLE001
        return [
            {
                "name": "api_import",
                "passed": False,
                "detail": f"{type(error).__name__}: {error}",
            }
        ]

    def record(name: str, passed: bool, detail: str) -> None:
        checks.append({"name": name, "passed": passed, "detail": detail})

    client = TestClient(
        create_app(
            knowledge_base=kb,
            internal_token=internal_token,
            required_version=required_version,
        )
    )
    headers = {"X-Internal-Token": internal_token}
    sample_question = "What are the private IPv4 ranges?"
    payload = {
        "question": sample_question,
        "language": "en",
        "mode": "general",
        "contentVersion": kb.version,
    }

    ready = client.get("/health/ready")
    ready_body = ready.json() if ready.status_code == 200 else {}
    record(
        "health_ready_ok",
        ready.status_code == 200
        and ready_body.get("status") == "ok"
        and ready_body.get("model") == MODEL_NAME
        and ready_body.get("requiredContentVersion") == required_version
        and ready_body.get("contentVersion") == kb.version == required_version
        and ready_body.get("loadedContentVersion") == required_version
        and ready_body.get("sectionCount") == kb.snapshot_section_count
        and ready_body.get("snapshotChecksum") == kb.snapshot_checksum
        and ready_body.get("snapshotValidation") == SNAPSHOT_VERIFIED
        and ready_body.get("ready") is True,
        f"status={ready.status_code} required={ready_body.get('requiredContentVersion')} "
        f"loaded={ready_body.get('loadedContentVersion')} "
        f"validation={ready_body.get('snapshotValidation')}",
    )

    missing_token = client.post("/v1/chat", json=payload)
    record(
        "missing_internal_token_rejected",
        missing_token.status_code == 401,
        f"status={missing_token.status_code}",
    )

    wrong_token = client.post(
        "/v1/chat", json=payload, headers={"X-Internal-Token": "wrong"}
    )
    record(
        "wrong_internal_token_rejected",
        wrong_token.status_code == 401,
        f"status={wrong_token.status_code}",
    )

    ok = client.post("/v1/chat", json=payload, headers=headers)
    body = ok.json() if ok.status_code == 200 else {}
    record(
        "grounded_chat_ok",
        ok.status_code == 200
        and body.get("grounded") is True
        and bool(body.get("citations"))
        and body.get("model") == MODEL_NAME,
        f"status={ok.status_code}",
    )

    stale = client.post(
        "/v1/chat",
        json={**payload, "contentVersion": "v000"},
        headers=headers,
    )
    record(
        "stale_content_version_conflict",
        stale.status_code == 409
        and stale.json().get("detail", {}).get("code") == "CONTENT_VERSION_MISMATCH",
        f"status={stale.status_code}",
    )

    empty = client.post(
        "/v1/chat", json={**payload, "question": "   "}, headers=headers
    )
    record(
        "empty_question_rejected",
        empty.status_code == 422,
        f"status={empty.status_code}",
    )

    bad_json = client.post(
        "/v1/chat",
        content="{not json",
        headers={**headers, "Content-Type": "application/json"},
    )
    record(
        "malformed_json_rejected",
        bad_json.status_code == 422,
        f"status={bad_json.status_code}",
    )

    unavailable_client = TestClient(
        create_app(
            load_error="Knowledge base unavailable.",
            internal_token=internal_token,
            required_version=required_version,
        )
    )
    unavailable = unavailable_client.post(
        "/v1/chat", json=payload, headers=headers
    )
    record(
        "unavailable_kb_returns_503",
        unavailable.status_code == 503,
        f"status={unavailable.status_code}",
    )
    unavailable_ready = unavailable_client.get("/health/ready")
    if unavailable_ready.status_code != 503:
        # Keep the fixed eight-check contract but never hide a readiness bug.
        checks.append(
            {
                "name": "unavailable_kb_ready_not_503",
                "passed": False,
                "detail": f"status={unavailable_ready.status_code}",
            }
        )
    return checks


def _human_audit_sample(results: list[dict[str, Any]], limit: int = 20) -> list[dict[str, Any]]:
    """Picks a deterministic bilingual sample of grounded answers for review."""
    grounded = [item for item in results if item["grounded"]]
    sample: list[dict[str, Any]] = []
    quota_per_language = max(1, limit // 2)
    for language in ("en", "ar"):
        language_items = [item for item in grounded if item["language"] == language]
        for item in language_items[:quota_per_language]:
            sample.append(
                {
                    "caseId": item["id"],
                    "category": item["category"],
                    "language": language,
                    "question": item["question"],
                    "answer": item["answer"],
                    "citations": item["citations"],
                    "status": "pending_review",
                    "reviewerNotes": "",
                }
            )
    return sample


def run(
    corpus_path: Path,
    snapshot_path: Path,
    report_path: Path | None,
    required_version: str = DEFAULT_REQUIRED_VERSION,
) -> int:
    from snapshot import SnapshotValidationError
    from tutor import KnowledgeBase, load_sections

    corpus = _load_json(corpus_path)
    try:
        document, sections = load_sections(snapshot_path, required_version)
    except SnapshotValidationError as error:
        print(
            f"Snapshot validation failed for {snapshot_path}: {error} "
            f"(validation={error.validation_status})"
        )
        return 2
    if document.content_version != required_version:
        print(
            f"Snapshot contentVersion {document.content_version} does not match "
            f"required {required_version}"
        )
        return 2
    if document.validation_status != SNAPSHOT_VERIFIED:
        print(f"Snapshot is not verified: {document.validation_status}")
        return 2
    kb = KnowledgeBase(
        document.content_version,
        sections,
        snapshot_checksum=document.snapshot_checksum,
    )
    version = kb.version

    real_source_ids = kb.all_source_ids
    real_courses = {section.course_id: section.course_title_en for section in sections}
    real_lessons: dict[str, dict[str, str]] = {}
    for section in sections:
        real_lessons.setdefault(section.lesson_id, {})[section.course_id] = section.course_id
    # A lesson belongs to exactly one course; detect malformed duplicates.
    lesson_course: dict[str, str] = {}
    for section in sections:
        previous = lesson_course.setdefault(section.lesson_id, section.course_id)
        if previous != section.course_id:
            real_lessons[section.lesson_id][previous] = "__mismatch__"

    results: list[dict[str, Any]] = []
    failures: list[dict[str, Any]] = []
    category_counts: Counter[str] = Counter()
    category_passed: Counter[str] = Counter()

    for case in corpus["cases"]:
        answer = kb.answer(
            question=case["question"],
            language=case.get("language", "en"),
            mode=case.get("mode", "general"),
            course_id=case.get("courseId"),
            lesson_id=case.get("lessonId"),
        )
        reasons = _evaluate_case(case, answer, real_source_ids, real_courses, real_lessons)
        category_counts[case["category"]] += 1
        passed = not reasons
        if passed:
            category_passed[case["category"]] += 1
        result = {
            "id": case["id"],
            "category": case["category"],
            "language": case.get("language", "en"),
            "mode": case.get("mode", "general"),
            "question": case["question"],
            "grounded": answer.grounded,
            "answer": answer.text,
            "citations": [citation.as_dict() for citation in answer.citations],
            "passed": passed,
            "reasons": reasons,
        }
        results.append(result)
        if not passed:
            failures.append(
                {
                    "id": case["id"],
                    "category": case["category"],
                    "question": case["question"],
                    "reasons": reasons,
                    "grounded": answer.grounded,
                    "citationIds": [citation.source_id for citation in answer.citations],
                }
            )

    api_checks = _api_checks(
        kb,
        internal_token="eval-internal-token",
        required_version=required_version,
    )
    grounded_total = sum(1 for item in results if item["grounded"])
    total = len(results)
    passed_total = total - len(failures)

    report = {
        "corpusVersion": corpus.get("corpusVersion"),
        "contentVersion": version,
        "requiredContentVersion": required_version,
        "model": MODEL_NAME,
        "snapshotChecksum": document.snapshot_checksum,
        "snapshotValidation": document.validation_status,
        "sectionCount": document.section_count,
        "lessonCount": kb.section_count,
        "aiSectionCount": document.section_count,
        "summary": {
            "total": total,
            "passed": passed_total,
            "failed": len(failures),
            "groundedRate": round(grounded_total / total, 4) if total else 0.0,
            "passRate": round(passed_total / total, 4) if total else 0.0,
            "byCategory": {
                category: {
                    "total": category_counts[category],
                    "passed": category_passed[category],
                    "failed": category_counts[category] - category_passed[category],
                }
                for category in sorted(category_counts)
            },
        },
        "apiChecks": api_checks,
        "failures": failures,
        "humanAudit": {
            "status": "pending",
            "sampleSize": 20,
            "note": corpus.get("humanAudit", {}).get("note", ""),
            "sample": _human_audit_sample(results),
        },
        "limitations": [
            "This corpus evaluates the deterministic extractive path only; the optional local Qwen3 result is evaluated separately by scripts/evaluate_direct_vs_rag.py, and laptop+phone concurrency benchmarking remains open.",
            "Queries are predominantly English/Arabic with some code-switching; paraphrase robustness beyond lexical overlap is not claimed.",
            "Timeout, offline/outage, rate-limit and active-quiz blocking are covered by the FastAPI tests and the backend proxy tests, not by this corpus runner.",
            "The human audit sample is pending; this report must not be read as a completed human audit.",
        ],
    }

    print(
        f"Evaluated {total} cases against {MODEL_NAME} "
        f"(content {version}, {kb.section_count} sections): "
        f"{passed_total} passed, {len(failures)} failed, "
        f"grounded rate {report['summary']['groundedRate']:.1%}"
    )
    for category, counts in report["summary"]["byCategory"].items():
        print(f"  {category}: {counts['passed']}/{counts['total']} passed")
    for failure in failures[:25]:
        print(f"  FAIL {failure['id']} [{failure['category']}]: {failure['reasons']}")
    if failures:
        print(f"  ... {len(failures)} failures total")
    for check in api_checks:
        print(f"  API {check['name']}: {'pass' if check['passed'] else 'FAIL'} ({check['detail']})")

    if report_path is not None:
        report_path.parent.mkdir(parents=True, exist_ok=True)
        report_path.write_text(
            json.dumps(report, ensure_ascii=False, indent=2) + "\n", "utf-8"
        )
        print(f"Report written to {report_path}")

    api_ok = all(check["passed"] for check in api_checks)
    return 0 if not failures and api_ok else 1


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--corpus", type=Path, default=DEFAULT_CORPUS)
    parser.add_argument("--snapshot", type=Path, default=DEFAULT_SNAPSHOT)
    parser.add_argument(
        "--required-version", default=DEFAULT_REQUIRED_VERSION
    )
    parser.add_argument("--report", type=Path, default=DEFAULT_REPORT)
    parser.add_argument("--no-report", action="store_true")
    args = parser.parse_args(argv)
    return run(
        args.corpus,
        args.snapshot,
        None if args.no_report else args.report,
        args.required_version,
    )


if __name__ == "__main__":
    sys.exit(main())
