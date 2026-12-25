"""N5-02/N5-03 tests for the local v004 AI service.

Run from `networking-fundamentals/ai_service`:
    python -m pytest tests -q

The tests build self-contained synthetic v004 snapshots so they exercise the
same fail-closed loader, readiness contract, BM25 retrieval, bilingual
citations, scope filters, and HTTP guards as production without depending on
the ignored `.local/ai-sections-v004.json` file.
"""

from __future__ import annotations

import copy
import json
import sys
from pathlib import Path
from typing import Any

import pytest
from fastapi.testclient import TestClient

sys.path.insert(0, str(Path(__file__).resolve().parent.parent))

import main  # noqa: E402
from snapshot import (  # noqa: E402
    STATE_INVALID,
    STATE_MISSING,
    STATE_VERSION_MISMATCH,
    STATE_VERIFIED,
    SnapshotValidationError,
    compute_section_checksum,
    compute_snapshot_checksum,
    load_snapshot_document,
)
from tutor import KnowledgeBase, load_sections  # noqa: E402

TOKEN = "test-internal-token"
HEADERS = {"X-Internal-Token": TOKEN}
REQUIRED_VERSION = "v004"

LESSON_SPECS: list[dict[str, Any]] = [
    {
        "courseId": "course-01",
        "courseTitle": {"en": "Networking Fundamentals", "ar": "أساسيات الشبكات"},
        "lessonId": "lesson-01-01",
        "lessonTitle": {"en": "What is a Network?", "ar": "ما هي الشبكة؟"},
        "order": 1,
        "refs": ["lesson-01-01#sec-01", "lesson-01-01#sec-02"],
        "en": (
            "A network connects devices so they can share data over links. "
            "A node is an endpoint device and a link carries data between nodes. "
            "A LAN covers a small area while a WAN spans a larger region."
        ),
        "ar": (
            "تربط الشبكة الأجهزة لتبادل البيانات عبر الروابط. "
            "العقدة جهاز متصل بالشبكة، والرابط ينقل البيانات. "
            "تغطي الشبكة المحلية مساحة صغيرة بينما تمتد الشبكة الواسعة مساحة أكبر."
        ),
    },
    {
        "courseId": "course-01",
        "courseTitle": {"en": "Networking Fundamentals", "ar": "أساسيات الشبكات"},
        "lessonId": "lesson-01-02",
        "lessonTitle": {"en": "Network Topologies", "ar": "طوبولوجيا الشبكات"},
        "order": 2,
        "refs": ["lesson-01-02#sec-01"],
        "en": (
            "A star topology connects nodes to a central switch. "
            "The central switch is a single point of failure. "
            "A home LAN is an example of a star topology."
        ),
        "ar": (
            "تربط طوبولوجيا النجمة العقد بمبدل مركزي، والمبدل نقطة فشل واحدة. "
            "طوبولوجيا النجمة مثال شائع في الشبكات المحلية."
        ),
    },
    {
        "courseId": "course-02",
        "courseTitle": {"en": "IP Addressing", "ar": "عنونة IP"},
        "lessonId": "lesson-02-01",
        "lessonTitle": {"en": "IPv4 Addresses", "ar": "عناوين IPv4"},
        "order": 1,
        "refs": ["lesson-02-01#sec-01"],
        "en": "An IPv4 address has four octets. A subnet mask separates the network and host parts.",
        "ar": "يتكون عنوان IPv4 من أربع ثمانيات. يفصل قناع الشبكة بين جزء الشبكة وجزء المضيف.",
    },
    {
        "courseId": "course-02",
        "courseTitle": {"en": "IP Addressing", "ar": "عنونة IP"},
        "lessonId": "lesson-02-02",
        "lessonTitle": {
            "en": "Public and Private Addressing",
            "ar": "العنونة العامة والخاصة",
        },
        "order": 2,
        "refs": ["lesson-02-02#sec-01"],
        "en": (
            "Private IPv4 ranges are 10.0.0.0/8, 172.16.0.0/12, and 192.168.0.0/16. "
            "Public addresses are routed on the internet. "
            "NAT translates private addresses at a home router."
        ),
        "ar": (
            "نطاقات IPv4 الخاصة هي 10.0.0.0/8 و172.16.0.0/12 و192.168.0.0/16. "
            "تعمل NAT على ترجمة العناوين الخاصة في موجه المنزل."
        ),
    },
    {
        "courseId": "course-03",
        "courseTitle": {"en": "Subnetting and VLSM", "ar": "التقسيم الفرعي للشبكات وVLSM"},
        "lessonId": "lesson-03-01",
        "lessonTitle": {"en": "Subnetting", "ar": "التقسيم الفرعي للشبكات"},
        "order": 1,
        "refs": ["lesson-03-01#sec-01"],
        "en": "Subnetting divides a network into smaller subnets using a subnet mask.",
        "ar": "يقسم التقسيم الفرعي الشبكة إلى شبكات فرعية أصغر باستخدام قناع الشبكة.",
    },
    {
        "courseId": "course-03",
        "courseTitle": {"en": "Subnetting and VLSM", "ar": "التقسيم الفرعي للشبكات وVLSM"},
        "lessonId": "lesson-03-02",
        "lessonTitle": {"en": "Subnetting and VLSM", "ar": "التقسيم الفرعي للشبكات وVLSM"},
        "order": 2,
        "refs": ["lesson-03-02#sec-01"],
        "en": (
            "VLSM lets each subnet use a different mask size. "
            "A segment with 50 hosts needs a /26 with 62 usable addresses, "
            "while 10 hosts can use a /28 with 14 usable addresses."
        ),
        "ar": (
            "يسمح VLSM لكل شبكة فرعية باستخدام حجم قناع مختلف. "
            "تحتاج الشبكة التي تضم 50 مضيفا إلى /26 بينما تستخدم 10 مضيفين /28."
        ),
    },
    {
        "courseId": "course-04",
        "courseTitle": {"en": "Routing and Switching", "ar": "التوجيه والتبديل"},
        "lessonId": "lesson-04-01",
        "lessonTitle": {"en": "Routing and Switching", "ar": "التوجيه والتبديل"},
        "order": 1,
        "refs": ["lesson-04-01#sec-01"],
        "en": (
            "Switches forward frames using MAC addresses. "
            "VLANs group switch ports into separate broadcast domains."
        ),
        "ar": (
            "تقوم المبدلات بإعادة توجيه الإطارات باستخدام عناوين MAC. "
            "تجمع VLANs المنافذ في نطاقات بث منفصلة."
        ),
    },
    {
        "courseId": "course-04",
        "courseTitle": {"en": "Routing and Switching", "ar": "التوجيه والتبديل"},
        "lessonId": "lesson-04-02",
        "lessonTitle": {"en": "Static and Dynamic Routing", "ar": "التوجيه الثابت والديناميكي"},
        "order": 2,
        "refs": ["lesson-04-02#sec-01"],
        "en": "A static route is configured manually while dynamic routing protocols exchange routes automatically.",
        "ar": "يتم إعداد المسار الثابت يدويا بينما تتبادل بروتوكولات التوجيه الديناميكي المسارات تلقائيا.",
    },
    {
        "courseId": "course-05",
        "courseTitle": {"en": "Network Services", "ar": "خدمات الشبكة"},
        "lessonId": "lesson-05-01",
        "lessonTitle": {"en": "DNS and DHCP", "ar": "DNS وDHCP"},
        "order": 1,
        "refs": ["lesson-05-01#sec-01"],
        "en": (
            "DNS resolves names into IP addresses. "
            "DHCP assigns IP addresses and configuration to clients automatically."
        ),
        "ar": (
            "يحول DNS الأسماء إلى عناوين IP. "
            "يوزع DHCP عناوين IP والإعدادات على العملاء تلقائيا."
        ),
    },
    {
        "courseId": "course-05",
        "courseTitle": {"en": "Network Services", "ar": "خدمات الشبكة"},
        "lessonId": "lesson-05-02",
        "lessonTitle": {"en": "HTTP and Email", "ar": "HTTP والبريد"},
        "order": 2,
        "refs": ["lesson-05-02#sec-01"],
        "en": "HTTP transfers web pages and SMTP sends email messages.",
        "ar": "ينقل HTTP صفحات الويب ويرسل SMTP رسائل البريد.",
    },
    {
        "courseId": "course-06",
        "courseTitle": {"en": "Network Security Basics", "ar": "أساسيات أمن الشبكات"},
        "lessonId": "lesson-06-01",
        "lessonTitle": {"en": "Network Security Basics", "ar": "أساسيات أمن الشبكات"},
        "order": 1,
        "refs": ["lesson-06-01#sec-01"],
        "en": (
            "Phishing email tricks users into revealing credentials. "
            "Multi-factor authentication protects accounts and data."
        ),
        "ar": (
            "يخدع بريد التصيد المستخدمين لكشف بيانات الاعتماد. "
            "تحمي المصادقة متعددة العوامل الحساب."
        ),
    },
    {
        "courseId": "course-06",
        "courseTitle": {"en": "Network Security Basics", "ar": "أساسيات أمن الشبكات"},
        "lessonId": "lesson-06-02",
        "lessonTitle": {
            "en": "Troubleshooting Methodology",
            "ar": "منهجية استكشاف الأخطاء",
        },
        "order": 2,
        "refs": ["lesson-06-02#sec-01"],
        "en": (
            "When there is no internet connection, check the link light, "
            "IP configuration, gateway, and DNS resolution step by step. "
            "Change one variable at a time."
        ),
        "ar": (
            "عند انقطاع الإنترنت افحص ضوء الرابط وإعدادات IP والبوابة وDNS خطوة بخطوة. "
            "غيّر متغيرا واحدا في كل مرة."
        ),
    },
]


def build_snapshot_document(version: str = REQUIRED_VERSION) -> dict[str, Any]:
    """Builds a valid v004 snapshot document with chained checksums."""
    sections: list[dict[str, Any]] = []
    for spec in LESSON_SPECS:
        course_number = spec["courseId"].split("-")[1]
        lesson_number = spec["lessonId"].split("-")[2]
        for language, suffix in (("en", "001"), ("ar", "002")):
            ai_section_id = f"ai-c{course_number}-l{lesson_number}-{suffix}"
            base = {
                "aiSectionId": ai_section_id,
                "contentVersion": version,
                "courseId": spec["courseId"],
                "courseTitle": dict(spec["courseTitle"]),
                "lessonId": spec["lessonId"],
                "lessonTitle": dict(spec["lessonTitle"]),
                "language": language,
                "body": spec[language],
                "sourceRef": f"{spec['lessonId']}#sections",
                "sourceSectionRefs": list(spec["refs"]),
                "order": (spec["order"] - 1) * 2 + (1 if language == "en" else 2),
                "approved": True,
                "sourceChecksum": ("%064x" % (len(sections) + 1)),
            }
            sections.append({**base, "checksum": compute_section_checksum(base)})
    sections.sort(key=lambda item: (item["order"], item["aiSectionId"]))
    document: dict[str, Any] = {
        "snapshotFormatVersion": 1,
        "contentVersion": version,
        "model": "grounded-retrieval-v1",
        "sectionCount": len(sections),
        "sections": sections,
        "snapshotChecksum": "",
    }
    document["snapshotChecksum"] = compute_snapshot_checksum(document)
    return document


def write_snapshot(
    path: Path,
    document: dict[str, Any] | None = None,
    *,
    version: str = REQUIRED_VERSION,
) -> Path:
    content = document if document is not None else build_snapshot_document(version)
    path.write_text(json.dumps(content, ensure_ascii=False, indent=2), "utf-8")
    return path


def build_kb(path: Path) -> tuple[KnowledgeBase, Any]:
    document, sections = load_sections(path, REQUIRED_VERSION)
    kb = KnowledgeBase(
        document.content_version,
        sections,
        snapshot_checksum=document.snapshot_checksum,
    )
    return kb, document


def build_client(
    tmp_path: Path,
) -> tuple[TestClient, KnowledgeBase, Any, Path]:
    path = write_snapshot(tmp_path / "ai-sections-v004.json")
    kb, document = build_kb(path)
    client = TestClient(
        main.create_app(
            knowledge_base=kb,
            internal_token=TOKEN,
            required_version=REQUIRED_VERSION,
            content_file=path,
        )
    )
    return client, kb, document, path


def ask(
    client: TestClient,
    question: str,
    *,
    language: str = "en",
    mode: str = "general",
    **extra: object,
) -> dict[str, Any]:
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


def test_health_live_and_ready_report_v004_snapshot(tmp_path: Path) -> None:
    client, kb, document, _ = build_client(tmp_path)

    for endpoint, expected_status in (("/health/live", "ok"), ("/health/ready", "ok")):
        response = client.get(endpoint)
        assert response.status_code == 200, endpoint
        payload = response.json()
        assert payload["status"] == expected_status
        assert payload["model"] == "grounded-retrieval-v1"
        assert payload["requiredContentVersion"] == "v004"
        assert payload["contentVersion"] == "v004"
        assert payload["loadedContentVersion"] == "v004"
        assert payload["sectionCount"] == kb.snapshot_section_count == document.section_count
        assert payload["snapshotChecksum"] == document.snapshot_checksum
        assert payload["snapshotValidation"] == STATE_VERIFIED
        assert payload["ready"] is True


def test_snapshot_loader_rejects_wrong_version_and_missing_file(tmp_path: Path) -> None:
    path = write_snapshot(tmp_path / "ai-sections-v004.json")
    with pytest.raises(SnapshotValidationError) as wrong:
        load_snapshot_document(path, "v003")
    assert wrong.value.validation_status == STATE_VERSION_MISMATCH
    assert wrong.value.content_version == "v004"

    with pytest.raises(SnapshotValidationError) as missing:
        load_snapshot_document(tmp_path / "missing.json", "v004")
    assert missing.value.validation_status == STATE_MISSING

    load_snapshot_document(path, "v004")  # still intact after failed reads


@pytest.mark.parametrize(
    ("mutation", "message", "reseal"),
    [
        (lambda doc: doc["sections"][0].__setitem__("body", "tampered"), "checksum", False),
        (lambda doc: doc.__setitem__("snapshotChecksum", "0" * 64), "snapshotChecksum", False),
        (lambda doc: doc["sections"][0].pop("courseTitle"), "fields mismatch", True),
        (lambda doc: doc["sections"][0].pop("sourceSectionRefs"), "fields mismatch", True),
        (lambda doc: doc["sections"][0].pop("sourceChecksum"), "fields mismatch", True),
        (lambda doc: doc.pop("model"), "top-level fields mismatch", False),
        (lambda doc: doc["sections"][0].__setitem__("language", "fr"), "language", True),
        (lambda doc: doc["sections"][0].__setitem__("approved", False), "approved", True),
        (
            lambda doc: doc["sections"][0].__setitem__(
                "body", doc["sections"][0]["body"] + " correctOptionId: a"
            ),
            "forbidden",
            True,
        ),
        (lambda doc: doc["sections"][0].__setitem__("lessonId", "lesson-02-01"), "does not belong", True),
        (lambda doc: doc["sections"][0].__setitem__("sourceRef", "lesson-01-01#other"), "sourceRef", True),
        (lambda doc: doc["sections"][0].__setitem__("sourceSectionRefs", ["bad-ref"]), "sourceSectionRefs", True),
        (lambda doc: doc["sections"][0].__setitem__("contentVersion", "v003"), "contentVersion", True),
        (lambda doc: doc.__setitem__("sectionCount", 999), "sectionCount", True),
    ],
)
def test_snapshot_loader_rejects_tampering(
    tmp_path: Path, mutation: Any, message: str, reseal: bool
) -> None:
    document = build_snapshot_document()
    mutation(document)
    if reseal:
        # Recompute only the snapshot digest so validation must reject the
        # mutated field itself rather than the envelope checksum.
        document["snapshotChecksum"] = compute_snapshot_checksum(document)
    path = write_snapshot(tmp_path / "tampered.json", document)
    with pytest.raises(SnapshotValidationError) as error:
        load_snapshot_document(path, "v004")
    assert error.value.validation_status == STATE_INVALID
    assert message.lower() in str(error.value).lower()
    with pytest.raises(SnapshotValidationError):
        load_sections(path, "v004")


def test_snapshot_loader_rejects_duplicates_and_incomplete_bilingual(
    tmp_path: Path,
) -> None:
    # Duplicate aiSectionId (re-checksummed so only duplicate detection fails).
    document = build_snapshot_document()
    duplicate = copy.deepcopy(document["sections"][2])
    document["sections"].append(duplicate)
    document["sectionCount"] = len(document["sections"])
    document["snapshotChecksum"] = compute_snapshot_checksum(document)
    path = write_snapshot(tmp_path / "duplicate.json", document)
    with pytest.raises(SnapshotValidationError, match="duplicate aiSectionId"):
        load_snapshot_document(path, "v004")

    # Missing one language section for a lesson.
    document = build_snapshot_document()
    document["sections"] = [
        section
        for section in document["sections"]
        if not (
            section["lessonId"] == "lesson-01-01" and section["language"] == "ar"
        )
    ]
    document["sectionCount"] = len(document["sections"])
    document["snapshotChecksum"] = compute_snapshot_checksum(document)
    path = write_snapshot(tmp_path / "missing-language.json", document)
    with pytest.raises(SnapshotValidationError):
        load_sections(path, "v004")


def test_readiness_rejects_v003_knowledge_base(tmp_path: Path) -> None:
    path = write_snapshot(tmp_path / "ai-sections-v004.json")
    kb, _ = build_kb(path)
    old_kb = KnowledgeBase("v003", kb.sections, snapshot_checksum=kb.snapshot_checksum)
    client = TestClient(
        main.create_app(
            knowledge_base=old_kb,
            internal_token=TOKEN,
            required_version=REQUIRED_VERSION,
        )
    )

    live = client.get("/health/live")
    ready = client.get("/health/ready")
    assert live.status_code == 200
    live_body = live.json()
    assert live_body["requiredContentVersion"] == "v004"
    assert live_body["loadedContentVersion"] == "v003"
    assert live_body["snapshotValidation"] == STATE_VERSION_MISMATCH
    assert live_body["ready"] is False

    assert ready.status_code == 503
    ready_body = ready.json()
    assert ready_body["status"] == "not_ready"
    assert ready_body["ready"] is False
    assert ready_body["requiredContentVersion"] == "v004"
    assert ready_body["loadedContentVersion"] == "v003"
    assert ready_body["detail"]["code"] == "UNAVAILABLE"

    chat = client.post(
        "/v1/chat", headers=HEADERS, json={"question": "What is a network?"}
    )
    assert chat.status_code == 503


def test_readiness_rejects_tampered_snapshot_file(tmp_path: Path) -> None:
    document = build_snapshot_document()
    document["sections"][0]["body"] += " tampered"
    path = write_snapshot(tmp_path / "tampered.json", document)
    client = TestClient(
        main.create_app(
            internal_token=TOKEN,
            required_version=REQUIRED_VERSION,
            content_file=path,
        )
    )

    ready = client.get("/health/ready")
    assert ready.status_code == 503
    body = ready.json()
    assert body["ready"] is False
    assert body["snapshotValidation"] == STATE_INVALID
    assert body["requiredContentVersion"] == "v004"
    assert body["contentVersion"] == "v004"
    assert body["snapshotChecksum"] == document["snapshotChecksum"]
    assert body["sectionCount"] == 0

    live = client.get("/health/live")
    assert live.status_code == 200
    assert live.json()["ready"] is False

    chat = client.post(
        "/v1/chat", headers=HEADERS, json={"question": "What is a network?"}
    )
    assert chat.status_code == 503


def test_missing_snapshot_is_not_ready(tmp_path: Path) -> None:
    client = TestClient(
        main.create_app(
            internal_token=TOKEN,
            required_version=REQUIRED_VERSION,
            content_file=tmp_path / "missing.json",
        )
    )
    live = client.get("/health/live")
    ready = client.get("/health/ready")
    assert live.status_code == 200
    assert live.json()["snapshotValidation"] == STATE_MISSING
    assert live.json()["ready"] is False
    assert ready.status_code == 503
    assert ready.json()["snapshotValidation"] == STATE_MISSING


def test_knowledge_base_contains_only_approved_prose_and_provenance(
    tmp_path: Path,
) -> None:
    _, kb, document, _ = build_client(tmp_path)

    assert kb.version == "v004"
    assert kb.section_count == 12  # 12 bilingual lessons
    assert kb.snapshot_checksum == document.snapshot_checksum
    assert kb.sections
    forbidden = {
        "correctOptionId",
        "correctOptionIds",
        "correctAnswer",
        "correctAnswers",
        "explanation",
        "quizBank",
    }
    for section in kb.sections:
        assert section.source_refs("en")
        for ref in section.source_refs("en") + section.source_refs("ar"):
            assert ref.startswith(f"{section.lesson_id}#sec-")
        assert section.text_en and section.text_ar
        serialized = repr(section)
        for key in forbidden:
            assert key not in serialized


def test_chat_requires_internal_token(tmp_path: Path) -> None:
    client, _, _, _ = build_client(tmp_path)

    missing = client.post("/v1/chat", json={"question": "What is a LAN?"})
    wrong = client.post(
        "/v1/chat",
        headers={"X-Internal-Token": "wrong"},
        json={"question": "What is a LAN?"},
    )

    assert missing.status_code == 401
    assert wrong.status_code == 401


def test_english_question_returns_grounded_answer_with_real_citations(
    tmp_path: Path,
) -> None:
    client, kb, document, _ = build_client(tmp_path)
    payload = ask(client, "What are the private IPv4 address ranges?")

    assert payload["grounded"] is True
    assert payload["language"] == "en"
    assert payload["contentVersion"] == "v004"
    assert payload["citations"], "expected at least one citation"
    top = payload["citations"][0]
    assert top["lessonId"] == "lesson-02-02"
    assert top["sourceId"] == "lesson-02-02#sec-01"
    assert top["sectionId"] == "sec-01"
    assert top["lessonTitle"] == "Public and Private Addressing"
    assert top["courseTitle"] == "IP Addressing"
    assert top["sourceId"] in kb.all_source_ids
    assert "10.0.0.0/8" in payload["answer"]
    # Citations are structured from the source section, not invented text.
    assert "[" not in payload["answer"].split("\n")[0]
    assert payload["model"] == document.model


def test_cross_section_question_assembles_sections_that_cover_all_tokens(
    tmp_path: Path,
) -> None:
    client, _, _, _ = build_client(tmp_path)

    payload = ask(
        client, "What is the difference between a switch and a router?"
    )

    assert payload["grounded"] is True
    lesson_ids = {citation["lessonId"] for citation in payload["citations"]}
    assert "lesson-04-01" in lesson_ids
    assert len(lesson_ids) >= 2


def test_arabic_question_returns_arabic_grounded_answer(tmp_path: Path) -> None:
    client, kb, _, _ = build_client(tmp_path)
    payload = ask(client, "ما هو VLSM؟", language="ar", mode="course")

    assert payload["grounded"] is True
    assert payload["language"] == "ar"
    assert payload["mode"] == "course"
    assert payload["citations"]
    top = payload["citations"][0]
    assert top["lessonId"] == "lesson-03-02"
    assert top["sourceId"] == "lesson-03-02#sec-01"
    assert top["sourceId"] in kb.all_source_ids
    assert "استنادًا" in payload["answer"]
    assert "VLSM" in payload["answer"]


def test_course_and_lesson_filters_restrict_sources(tmp_path: Path) -> None:
    client, _, _, _ = build_client(tmp_path)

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
    assert topology_in_wrong_lesson["citations"] == []

    topology_in_right_lesson = ask(
        client,
        "What is a star topology?",
        mode="course",
        courseId="course-01",
        lessonId="lesson-01-02",
    )
    assert topology_in_right_lesson["grounded"] is True
    assert all(
        citation["lessonId"] == "lesson-01-02"
        for citation in topology_in_right_lesson["citations"]
    )


def test_scope_filter_does_not_cross_course_boundary_even_with_shared_words(
    tmp_path: Path,
) -> None:
    client, _, _, _ = build_client(tmp_path)
    # "region" appears in lesson-01-01 and "spans" in lesson-01-02; course
    # filtering must still keep citations inside the selected course.
    payload = ask(
        client,
        "What is a star topology?",
        mode="course",
        courseId="course-01",
        lessonId="lesson-01-02",
    )
    assert payload["grounded"] is True
    assert {c["courseId"] for c in payload["citations"]} == {"course-01"}
    assert {c["lessonId"] for c in payload["citations"]} == {"lesson-01-02"}


def test_out_of_scope_question_is_qualified_without_citations(
    tmp_path: Path,
) -> None:
    client, _, _, _ = build_client(tmp_path)

    payload = ask(client, "How do I bake a chocolate cake?")
    assert payload["grounded"] is False
    assert payload["citations"] == []
    assert "does not cover" in payload["answer"]

    arabic = ask(client, "كيف أخبز كعكة الشوكولاتة؟", language="ar")
    assert arabic["grounded"] is False
    assert arabic["citations"] == []
    assert "محتوى الدورة" in arabic["answer"]

    # A mostly off-topic question sharing generic words must not be grounded.
    climate = ask(client, "What causes climate change?")
    assert climate["grounded"] is False
    assert climate["citations"] == []


def test_content_version_mismatch_is_rejected(tmp_path: Path) -> None:
    client, _, _, _ = build_client(tmp_path)

    stale = client.post(
        "/v1/chat",
        headers=HEADERS,
        json={"question": "What is a LAN?", "contentVersion": "v001"},
    )
    legacy = client.post(
        "/v1/chat",
        headers=HEADERS,
        json={"question": "What is a LAN?", "contentVersion": "v003"},
    )
    current = client.post(
        "/v1/chat",
        headers=HEADERS,
        json={"question": "What is a LAN?", "contentVersion": "v004"},
    )

    assert stale.status_code == 409
    assert stale.json()["detail"]["code"] == "CONTENT_VERSION_MISMATCH"
    assert legacy.status_code == 409
    assert current.status_code == 200


def test_request_validation_rejects_bad_input(tmp_path: Path) -> None:
    client, _, _, _ = build_client(tmp_path)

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


def test_unavailable_knowledge_base_degrades_gracefully(tmp_path: Path) -> None:
    client = TestClient(
        main.create_app(
            knowledge_base=None,
            load_error="No approved content sections were found.",
            internal_token=TOKEN,
            required_version=REQUIRED_VERSION,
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
    assert live.json()["ready"] is False
    assert live.json()["snapshotValidation"] == STATE_INVALID
    assert ready.status_code == 503
    assert ready.json()["detail"]["code"] == "UNAVAILABLE"
    assert chat.status_code == 503
    assert chat.json()["detail"]["code"] == "UNAVAILABLE"


def test_arabic_question_grounds_after_light_prefix_normalization(
    tmp_path: Path,
) -> None:
    client, kb, _, _ = build_client(tmp_path)
    payload = ask(
        client,
        "ما هي العقدة والرابط في الشبكة؟",
        language="ar",
    )

    assert payload["grounded"] is True
    source_ids = {citation["sourceId"] for citation in payload["citations"]}
    assert "lesson-01-01#sec-01" in source_ids
    assert all(
        citation["sourceId"] in kb.all_source_ids
        for citation in payload["citations"]
    )
    assert "العقدة" in payload["answer"]
    assert "تربط الشبكة" in payload["answer"]


def test_code_switched_question_retrieves_matching_section(tmp_path: Path) -> None:
    client, kb, _, _ = build_client(tmp_path)
    payload = ask(client, "What is عقدة in a network?", language="en")

    assert payload["grounded"] is True
    source_ids = {citation["sourceId"] for citation in payload["citations"]}
    assert "lesson-01-01#sec-01" in source_ids
    assert all(citation["sourceId"] in kb.all_source_ids for citation in payload["citations"])
    # English mode returns English approved prose, not mixed-language text.
    assert "A network connects devices" in payload["answer"]


def test_unknown_uppercase_acronym_is_not_grounded_on_generic_words(
    tmp_path: Path,
) -> None:
    client, _, _, _ = build_client(tmp_path)

    for question in (
        "How does the BGP routing protocol work?",
        "What is an SQL inner join?",
        "How do I learn Spanish quickly?",
        "What are the rules of chess?",
    ):
        payload = ask(client, question)
        assert payload["grounded"] is False, question
        assert payload["citations"] == [], question


def test_plural_forms_match_approved_content(tmp_path: Path) -> None:
    client, _, _, _ = build_client(tmp_path)
    payload = ask(client, "What do VLANs do?", language="en")

    assert payload["grounded"] is True
    assert any(
        citation["sourceId"] == "lesson-04-01#sec-01"
        for citation in payload["citations"]
    )


def test_health_contract_includes_snapshot_validation_fields(tmp_path: Path) -> None:
    """The health payload always exposes the v004 snapshot metadata."""
    client, _, document, _ = build_client(tmp_path)
    expected_keys = {
        "status",
        "model",
        "requiredContentVersion",
        "loadedContentVersion",
        "contentVersion",
        "sectionCount",
        "snapshotChecksum",
        "snapshotValidation",
        "ready",
    }
    for endpoint in ("/health/live", "/health/ready"):
        payload = client.get(endpoint).json()
        assert expected_keys.issubset(payload.keys()), endpoint
        assert payload["snapshotValidation"] == STATE_VERIFIED
        assert payload["snapshotChecksum"] == document.snapshot_checksum
