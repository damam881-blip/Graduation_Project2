"""N5-02/N5-03 tests for the local AI service.

Run from `networking-fundamentals/ai_service`:
    python -m pytest tests -q
"""

from __future__ import annotations

import sys
from pathlib import Path

from fastapi.testclient import TestClient

sys.path.insert(0, str(Path(__file__).resolve().parent.parent))

import main  # noqa: E402
from tutor import KnowledgeBase, load_sections  # noqa: E402

TOKEN = "test-internal-token"
HEADERS = {"X-Internal-Token": TOKEN}
CONTENT_ROOT = Path(__file__).resolve().parents[2] / "backend" / "content"


def build_client() -> tuple[TestClient, KnowledgeBase]:
    version, sections = load_sections(CONTENT_ROOT)
    kb = KnowledgeBase(version, sections)
    return TestClient(main.create_app(kb, internal_token=TOKEN)), kb


def ask(
    client: TestClient,
    question: str,
    *,
    language: str = "en",
    mode: str = "general",
    **extra: object,
) -> dict:
    response = client.post(
        "/v1/chat",
        headers=HEADERS,
        json={
            "question": question,
            "language": language,
            "mode": mode,
            **extra,
        },
    )
    assert response.status_code == 200, response.text
    return response.json()


def test_health_live_and_ready_report_loaded_content() -> None:
    client, kb = build_client()

    live = client.get("/health/live")
    assert live.status_code == 200
    assert live.json()["status"] == "ok"

    ready = client.get("/health/ready")
    assert ready.status_code == 200
    payload = ready.json()
    assert payload["status"] == "ok"
    assert payload["contentVersion"] == kb.version == "v003"
    assert payload["sectionCount"] == kb.section_count > 0
    assert payload["model"] == "grounded-retrieval-v1"


def test_knowledge_base_contains_only_approved_public_prose() -> None:
    _, kb = build_client()

    assert kb.version == "v003"
    sections = kb.sections
    assert sections, "expected approved sections"
    forbidden = {
        "correctOptionId",
        "correctOptionIds",
        "correctAnswer",
        "correctAnswers",
        "explanation",
        "quizBank",
    }
    for section in sections:
        assert "#" in section.source_id
        assert section.section_id.startswith("sec-")
        assert section.text_en or section.text_ar
        serialized = repr(section)
        for key in forbidden:
            assert key not in serialized


def test_chat_requires_internal_token() -> None:
    client, _ = build_client()

    missing = client.post("/v1/chat", json={"question": "What is a LAN?"})
    wrong = client.post(
        "/v1/chat",
        headers={"X-Internal-Token": "wrong"},
        json={"question": "What is a LAN?"},
    )

    assert missing.status_code == 401
    assert wrong.status_code == 401


def test_english_question_returns_grounded_answer_with_real_citations() -> None:
    client, kb = build_client()
    payload = ask(client, "What are the private IPv4 address ranges?")

    assert payload["grounded"] is True
    assert payload["language"] == "en"
    assert payload["contentVersion"] == kb.version
    assert payload["citations"], "expected at least one citation"
    top = payload["citations"][0]
    assert top["lessonId"] == "lesson-02-02"
    assert top["sourceId"] in {s.source_id for s in kb.sections}
    assert top["lessonTitle"] == "Public and Private Addressing"
    assert "10.0.0.0/8" in payload["answer"]
    # Citations are structured from the source section, not invented text.
    assert "[" not in payload["answer"].split("\n")[0]


def test_arabic_question_returns_arabic_grounded_answer() -> None:
    client, kb = build_client()
    payload = ask(client, "ما هو VLSM؟", language="ar", mode="course")

    assert payload["grounded"] is True
    assert payload["language"] == "ar"
    assert payload["mode"] == "course"
    assert payload["citations"]
    top = payload["citations"][0]
    assert top["lessonId"] == "lesson-03-02"
    assert top["sourceId"] in {s.source_id for s in kb.sections}
    assert "استنادًا" in payload["answer"]
    assert "VLSM" in payload["answer"]


def test_course_and_lesson_filters_restrict_sources() -> None:
    client, _ = build_client()

    dns_in_course_01 = ask(
        client, "What does DNS resolve?", mode="course", courseId="course-01"
    )
    assert dns_in_course_01["grounded"] is False
    assert dns_in_course_01["citations"] == []

    dns_in_course_05 = ask(
        client, "What does DNS resolve?", mode="course", courseId="course-05"
    )
    assert dns_in_course_05["grounded"] is True
    assert all(
        citation["courseId"] == "course-05"
        for citation in dns_in_course_05["citations"]
    )

    topology_in_wrong_lesson = ask(
        client,
        "What is a star topology?",
        mode="course",
        courseId="course-01",
        lessonId="lesson-01-01",
    )
    assert topology_in_wrong_lesson["grounded"] is False


def test_out_of_scope_question_is_qualified_without_citations() -> None:
    client, _ = build_client()

    payload = ask(client, "How do I bake a chocolate cake?")

    assert payload["grounded"] is False
    assert payload["citations"] == []
    assert "does not cover" in payload["answer"]


def test_unrelated_out_of_scope_question_in_arabic_is_localized() -> None:
    client, _ = build_client()

    payload = ask(client, "كيف أخبز كعكة الشوكولاتة؟", language="ar")

    assert payload["grounded"] is False
    assert payload["citations"] == []
    assert "محتوى الدورة" in payload["answer"]


def test_content_version_mismatch_is_rejected() -> None:
    client, _ = build_client()

    stale = client.post(
        "/v1/chat",
        headers=HEADERS,
        json={"question": "What is a LAN?", "contentVersion": "v001"},
    )
    current = client.post(
        "/v1/chat",
        headers=HEADERS,
        json={"question": "What is a LAN?", "contentVersion": "v003"},
    )

    assert stale.status_code == 409
    assert stale.json()["detail"]["code"] == "CONTENT_VERSION_MISMATCH"
    assert current.status_code == 200


def test_request_validation_rejects_bad_input() -> None:
    client, _ = build_client()

    assert (
        client.post(
            "/v1/chat",
            headers=HEADERS,
            json={"question": "   "},
        ).status_code
        == 422
    )
    assert (
        client.post(
            "/v1/chat",
            headers=HEADERS,
            json={"question": "x" * 1001},
        ).status_code
        == 422
    )
    assert (
        client.post(
            "/v1/chat",
            headers=HEADERS,
            json={"question": "hi", "language": "fr"},
        ).status_code
        == 422
    )
    assert (
        client.post(
            "/v1/chat",
            headers=HEADERS,
            json={"question": "hi", "courseId": "not-a-course"},
        ).status_code
        == 422
    )
    assert (
        client.post(
            "/v1/chat",
            headers=HEADERS,
            json={
                "question": "hi",
                "history": [
                    {"role": "user", "content": "x"} for _ in range(11)
                ],
            },
        ).status_code
        == 422
    )


def test_unavailable_knowledge_base_degrades_gracefully() -> None:
    client = TestClient(
        main.create_app(
            knowledge_base=None,
            load_error="No approved content sections were found.",
            internal_token=TOKEN,
        )
    )

    live = client.get("/health/live")
    ready = client.get("/health/ready")
    chat = client.post(
        "/v1/chat",
        headers=HEADERS,
        json={"question": "What is a LAN?"},
    )

    assert live.status_code == 200
    assert ready.status_code == 503
    assert ready.json()["detail"]["code"] == "UNAVAILABLE"
    assert chat.status_code == 503
    assert chat.json()["detail"]["code"] == "UNAVAILABLE"


def test_arabic_question_grounds_after_light_prefix_normalization() -> None:
    client, kb = build_client()
    payload = ask(
        client,
        "ما هي العقدة والرابط في الشبكة؟",
        language="ar",
    )

    assert payload["grounded"] is True
    source_ids = {citation["sourceId"] for citation in payload["citations"]}
    assert "lesson-01-01#sec-01" in source_ids
    assert all(
        citation["sourceId"] in {section.source_id for section in kb.sections}
        for citation in payload["citations"]
    )
    # Retrieval answers in the requested language even though both languages
    # are indexed for code-switched questions.
    assert "تربط **الشبكة**" in payload["answer"]


def test_code_switched_question_retrieves_matching_section() -> None:
    client, _ = build_client()
    payload = ask(client, "What is عقدة in a network?", language="en")

    assert payload["grounded"] is True
    source_ids = {citation["sourceId"] for citation in payload["citations"]}
    assert "lesson-01-01#sec-01" in source_ids
    # English mode returns English approved text, not mixed-language text.
    assert "A **network** connects devices" in payload["answer"]


def test_unknown_uppercase_acronym_is_not_grounded_on_generic_words() -> None:
    client, _ = build_client()

    for question in (
        "How does the BGP routing protocol work?",
        "What is an SQL inner join?",
        "How do I learn Spanish quickly?",
        "What are the rules of chess?",
    ):
        payload = ask(client, question)
        assert payload["grounded"] is False, question
        assert payload["citations"] == [], question


def test_plural_forms_match_approved_content() -> None:
    client, _ = build_client()
    payload = ask(client, "What do VLANs do?", language="en")

    assert payload["grounded"] is True
    assert any(
        citation["sourceId"] == "lesson-04-01#sec-03"
        for citation in payload["citations"]
    )
