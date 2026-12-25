from pathlib import Path
from types import SimpleNamespace

import pytest

from app.n5_04.retrieval import SharedKnowledgeRetriever
from app.n5_04.vendor.n5_evidence_sufficiency_gate_v2 import DECISION_FOUND

from integration.preview_overlay import (
    answer_coverage_failure,
    calculate_ipv4_subnet,
    extract_explicit_technical_markers_overlay,
    search_intent_overlay,
    split_question_into_intents_overlay,
)


KB = (
    Path(__file__).resolve().parents[1]
    / "fixtures"
    / "N5-KB-BATCH-01_RELEASE_v1.0.0"
)


def test_english_osi_tcp_ip_is_decomposed_into_three_evidence_tasks():
    result = split_question_into_intents_overlay(
        "What are the seven OSI layers, and how does TCP/IP group them?"
    )

    assert len(result) == 3
    assert "OSI" in result[0]
    assert "TCP/IP" in result[1]
    assert "OSI" in result[2] and "TCP/IP" in result[2]


def test_arabic_osi_tcp_ip_is_decomposed_into_three_evidence_tasks():
    result = split_question_into_intents_overlay(
        "ما هي طبقات نموذج OSI السبع، وكيف يقسم نموذج TCP/IP وظائفها؟"
    )

    assert len(result) == 3
    assert "OSI" in result[0]
    assert "TCP/IP" in result[1]
    assert "OSI" in result[2] and "TCP/IP" in result[2]


def test_arp_remote_subnet_question_is_split():
    result = split_question_into_intents_overlay(
        "How does ARP resolve an IPv4 address to a MAC address, "
        "and what happens when the destination is on a different subnet?"
    )

    assert len(result) == 2
    assert "ARP" in result[0]
    assert "different subnet" in result[1]


def test_ordinary_tcp_and_udp_conjunction_is_not_split():
    assert split_question_into_intents_overlay(
        "Explain TCP and UDP"
    ) == ["Explain TCP and UDP"]


def test_ipv4_cidr_is_kept_as_one_marker():
    markers = extract_explicit_technical_markers_overlay(
        "Calculate 10.20.30.77/26"
    )

    assert "10.20.30.77/26" in markers
    assert "10.20" not in markers
    assert "30.77" not in markers


@pytest.mark.parametrize(
    ("cidr", "expected"),
    [
        (
            "10.20.30.77/26",
            {
                "subnetMask": "255.255.255.192",
                "networkAddress": "10.20.30.64",
                "broadcastAddress": "10.20.30.127",
                "firstUsableHost": "10.20.30.65",
                "lastUsableHost": "10.20.30.126",
                "usableHostCount": 62,
            },
        ),
        (
            "192.168.1.10/31",
            {
                "networkAddress": "192.168.1.10",
                "broadcastAddress": None,
                "usableHostCount": 2,
                "specialCase": "point_to_point_31",
            },
        ),
        (
            "192.168.1.10/32",
            {
                "networkAddress": "192.168.1.10",
                "broadcastAddress": None,
                "usableHostCount": 1,
                "specialCase": "host_route_32",
            },
        ),
    ],
)
def test_deterministic_subnet_calculation(cidr, expected):
    result = calculate_ipv4_subnet(cidr)

    for key, value in expected.items():
        assert result[key] == value


def test_invalid_ipv4_prefix_is_rejected():
    with pytest.raises(ValueError):
        calculate_ipv4_subnet("192.168.1.10/33")


def test_incomplete_arabic_osi_answer_is_rejected():
    incomplete = (
        "نموذج OSI يتكون من سبع طبقات. "
        "الطبقة الفيزيائية تنقل البيانات، والطبقة الشبكة تتعامل مع IP."
    )

    failure = answer_coverage_failure(
        "ما هي طبقات نموذج OSI السبع، وكيف يقسم نموذج TCP/IP وظائفها؟",
        incomplete,
        "ar",
    )

    assert failure is not None


def test_complete_english_osi_tcp_ip_answer_passes_coverage_guard():
    answer = (
        "The seven OSI layers are Physical, Data Link, Network, "
        "Transport, Session, Presentation, and Application. "
        "The TCP/IP model groups networking into Application, "
        "Transport, Internet, and Link layers. This is an "
        "approximate mapping between the models."
    )

    assert answer_coverage_failure(
        "What are the seven OSI layers, and how does TCP/IP group them?",
        answer,
        "en",
    ) is None


def _select_chunk(retriever, service, payload, intent):
    candidates = search_intent_overlay(service, intent, payload)

    decision = retriever.evidence_decision(
        intent,
        candidates,
        language=payload.language,
    )

    assert decision.decision == DECISION_FOUND, decision.to_dict()
    return decision.candidate_chunk_id


def test_arp_retrieval_selects_purpose_and_remote_subnet_chunks():
    retriever = SharedKnowledgeRetriever(KB)

    question = (
        "How does ARP resolve an IPv4 address to a MAC address, "
        "and what happens when the destination is on a different subnet?"
    )

    payload = SimpleNamespace(
        question=question,
        language="en",
        course_id=None,
        lesson_id=None,
    )

    service = SimpleNamespace(retriever=retriever, top_k=5)
    intents = split_question_into_intents_overlay(question)

    selected = [
        _select_chunk(retriever, service, payload, intent)
        for intent in intents
    ]

    assert selected == [
        "KU-NET-003:purpose:en",
        "KU-NET-003:remote-subnet:en",
    ]


def test_arabic_osi_retrieval_selects_all_three_required_sections():
    retriever = SharedKnowledgeRetriever(KB)

    question = (
        "ما هي طبقات نموذج OSI السبع، وكيف يقسم نموذج TCP/IP وظائفها؟"
    )

    payload = SimpleNamespace(
        question=question,
        language="ar",
        course_id=None,
        lesson_id=None,
    )

    service = SimpleNamespace(retriever=retriever, top_k=5)
    intents = split_question_into_intents_overlay(question)

    selected = [
        _select_chunk(retriever, service, payload, intent)
        for intent in intents
    ]

    assert selected == [
        "KU-NET-001:osi-layers:ar",
        "KU-NET-001:tcp-ip:ar",
        "KU-NET-001:mapping:ar",
    ]


def test_cidr_with_final_sentence_period_is_calculated():
    from integration.preview_overlay import _subnet_request

    result = _subnet_request(
        "Calculate the subnet mask, network address, and usable addresses "
        "for 192.168.1.10/31."
    )

    assert result is not None
    assert result["calculation"]["specialCase"] == "point_to_point_31"
    assert result["calculation"]["usableHostCount"] == 2


def test_arabic_osi_tcp_ip_fallback_text_is_complete():
    from integration.preview_overlay import answer_coverage_failure

    question = "ما هي طبقات نموذج OSI السبع، وكيف يقسم نموذج TCP/IP وظائفها؟"

    answer = (
        "يتكون النموذج المرجعي OSI من سبع طبقات، من الأدنى إلى الأعلى: "
        "الطبقة الفيزيائية، طبقة ربط البيانات، طبقة الشبكة، طبقة النقل، "
        "طبقة الجلسة، طبقة العرض، وطبقة التطبيق. "
        "تعتمد قاعدة المعرفة نموذج TCP/IP المكوّن من أربع طبقات: "
        "التطبيق (Application)، النقل (Transport)، الإنترنت (Internet)، "
        "والوصلة (Link). "
        "الربط بين النموذجين تقريبي ومفاهيمي: تُجمع طبقات OSI الثلاث العليا، "
        "وهي التطبيق والعرض والجلسة، تحت طبقة التطبيق في TCP/IP، "
        "ولا يعني ذلك وجود تطابق حرفي واحد لواحد بين الطبقات."
    )

    assert answer_coverage_failure(question, answer, "ar") is None
