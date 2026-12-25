from __future__ import annotations

import ipaddress
import re
from copy import deepcopy
from typing import Any

from app.n5_04 import intent_splitter, orchestrator
from app.n5_04.vendor import n5_evidence_sufficiency_gate_v2 as gate


# Preserve the original N5-04 implementations.
_BASE_SPLITTER = intent_splitter.split_question_into_intents
_BASE_NORMALIZE = gate.normalize_anchor_terms
_BASE_EXTRACT = gate.extract_explicit_technical_markers
_BASE_BUILD_MESSAGES = orchestrator.build_n5_04_messages
_BASE_FINALIZE = orchestrator.finalize_generation_output
_BASE_PREVIEW = orchestrator.UnifiedTutorOrchestrator.preview

_INSTALLED = False

_COMPOUND_CUE = re.compile(
    r",\s*and\s+(?=(?:how|why|what|where|when|which)\b)"
    r"|،\s*و\s*(?=(?:كيف|لماذا|ماذا|ما|أين|متى|أي|هل)\b)",
    re.IGNORECASE,
)

_IPV4_CIDR = re.compile(
    r"(?<![A-Za-z0-9.])"
    r"(?:\d{1,3}\.){3}\d{1,3}/\d{1,2}"
    r"(?![A-Za-z0-9./])"
)

_SUBNET_INPUT = re.compile(
    r"(?<![A-Za-z0-9.])"
    r"((?:\d{1,3}\.){3}\d{1,3})\s*/\s*(\d{1,2})"
    r"(?![A-Za-z0-9./])"
)

_SUBNET_TRIGGER = re.compile(
    r"subnet|subnet mask|network address|broadcast|"
    r"host range|usable host|قناع|الشبكة الفرعية|"
    r"عنوان الشبكة|البث|المضيف|نطاق العناوين|مدى العناوين",
    re.IGNORECASE,
)


def _valid_ipv4(value: str) -> bool:
    try:
        parsed = ipaddress.ip_interface(value) if "/" in value else ipaddress.ip_address(value)
        return parsed.version == 4
    except ValueError:
        return False


def normalize_anchor_terms_overlay(values):
    values = list(values)
    output = _BASE_NORMALIZE(values)

    for value in values:
        for match in _IPV4_CIDR.finditer(str(value)):
            marker = match.group(0).casefold()
            if _valid_ipv4(marker):
                output.append(marker)

    return list(dict.fromkeys(output))


def extract_explicit_technical_markers_overlay(query: str) -> list[str]:
    markers = set()

    for match in _IPV4_CIDR.finditer(query):
        marker = match.group(0).casefold()
        if _valid_ipv4(marker):
            markers.add(marker)

    cleaned = _IPV4_CIDR.sub(" ", query)
    markers.update(_BASE_EXTRACT(cleaned))

    return sorted(markers)


def _is_arabic(text: str) -> bool:
    return bool(re.search(r"[\u0600-\u06FF]", text))


def _is_remote(text: str) -> bool:
    return bool(re.search(
        r"different\s+subnet|remote\s+(?:network|subnet)|"
        r"off[- ]?link|شبكة\s+(?:بعيدة|مختلفة)|"
        r"خارج\s+(?:الشبكة|النطاق)",
        text,
        re.IGNORECASE,
    ))


def _is_mapping(text: str) -> bool:
    return bool(re.search(
        r"\b(?:group|groups|grouping|map|mapping|relate|relationship|combine)\b"
        r"|يقسم|يجمع|تجمع|ترتبط|العلاقة|التجميع|الربط",
        text,
        re.IGNORECASE,
    ))


def split_question_into_intents_overlay(question: str) -> list[str]:
    """Decompose known compound networking questions into atomic tasks."""

    if not isinstance(question, str) or not question.strip():
        return _BASE_SPLITTER(question)

    original = question.strip()

    has_osi = bool(re.search(r"\bOSI\b", original, re.IGNORECASE))
    has_tcpip = bool(re.search(r"\bTCP\s*/\s*IP\b", original, re.IGNORECASE))

    # A complete OSI/TCP-IP comparison needs three independent evidence units.
    if has_osi and has_tcpip:
        if _is_arabic(original):
            return [
                "ما طبقات نموذج OSI السبع؟",
                "ما الطبقات الأربع لنموذج TCP/IP؟",
                "كيف ترتبط طبقات OSI بنموذج TCP/IP؟",
            ]

        return [
            "What are the seven OSI layers?",
            "What are the four TCP/IP layers?",
            "How do the OSI and TCP/IP models relate?",
        ]

    matches = list(_COMPOUND_CUE.finditer(original))

    if not matches:
        return _BASE_SPLITTER(original)

    segments = []
    start = 0

    for match in matches:
        segment = original[start:match.start()].strip(" \t\r\n,،;:—-")
        if not segment:
            raise intent_splitter.IntentSplitError(
                "explicit_intent_marker_has_no_preceding_clause"
            )

        segments.extend(_BASE_SPLITTER(segment))
        start = match.end()

    final_segment = original[start:].strip(" \t\r\n,،;:—-")
    if not final_segment:
        raise intent_splitter.IntentSplitError(
            "explicit_intent_marker_has_no_following_clause"
        )

    segments.extend(_BASE_SPLITTER(final_segment))

    if len(segments) > intent_splitter.MAX_INTENTS:
        raise intent_splitter.IntentSplitError("too_many_intents")

    return segments


def _previous_context(question: str, intent: str) -> str:
    position = question.casefold().find(intent.casefold())

    if position <= 0:
        return ""

    previous = question[:position]
    markers = _BASE_EXTRACT(previous)

    return " ".join(markers)


def _topic_expansions(intent: str, context: str, language: str) -> list[str]:
    query = f"{intent} {context}".casefold()

    if _is_remote(query):
        if language == "ar":
            return [
                "الشبكة البعيدة الموجه البوابة الافتراضية القفزة التالية "
                "جدول التوجيه عنوان MAC عنوان الوجهة إطار Ethernet"
            ]

        return [
            "remote network router default gateway next hop "
            "routing table destination IP gateway MAC Ethernet frame"
        ]

    if re.search(r"\barp\b|address resolution", query):
        if re.search(r"request|reply|cache|طلب|رد|ذاكرة", query):
            return [
                "ARP Request ARP Reply ARP cache broadcast "
                "target IPv4 address mapping"
            ]

        return [
            "Address Resolution Protocol ARP IPv4 Ethernet "
            "hardware address local link MAC next hop routing decision"
        ]

    if re.search(r"\bOSI\b", intent, re.IGNORECASE) and re.search(
        r"\bTCP\s*/\s*IP\b", intent, re.IGNORECASE
    ) and _is_mapping(intent):
        if language == "ar":
            return [
                "العلاقة بين النموذجين الربط التقريبي conceptual mapping "
                "Application Presentation Session طبقات التطبيق والعرض والجلسة"
            ]

        return [
            "approximate conceptual mapping OSI TCP/IP "
            "Application Presentation Session upper layers"
        ]

    if re.search(r"\bTCP\s*/\s*IP\b", intent, re.IGNORECASE):
        if language == "ar":
            return [
                "نموذج TCP/IP أربع طبقات التطبيق النقل الإنترنت الوصلة "
                "Application Transport Internet Link"
            ]

        return [
            "four-layer TCP/IP Internet model "
            "Application Transport Internet Link layers"
        ]

    if re.search(r"\bOSI\b", intent, re.IGNORECASE):
        if language == "ar":
            return [
                "طبقات OSI السبع الفيزيائية ربط البيانات الشبكة "
                "النقل الجلسة العرض التطبيق"
            ]

        return [
            "seven OSI layers physical data link network "
            "transport session presentation application"
        ]

    return []


def _section_priority(intent: str, candidate: dict[str, Any]) -> int:
    query = intent.casefold()
    section = str(candidate.get("sectionId", "")).casefold()

    if _is_remote(intent) and section == "remote-subnet":
        return 120

    if re.search(r"\barp\b", query):
        if re.search(r"request|reply|cache|طلب|رد|ذاكرة", query):
            if section == "request-reply-cache":
                return 120
        elif section == "purpose":
            return 110

    if (
        re.search(r"\bOSI\b", intent, re.IGNORECASE)
        and re.search(r"\bTCP\s*/\s*IP\b", intent, re.IGNORECASE)
        and _is_mapping(intent)
        and section == "mapping"
    ):
        return 130

    if re.search(r"\bTCP\s*/\s*IP\b", intent, re.IGNORECASE):
        if not _is_mapping(intent) and section == "tcp-ip":
            return 110

    if re.search(r"\bOSI\b", intent, re.IGNORECASE):
        if re.search(r"seven|7|سبع", intent, re.IGNORECASE):
            if section == "osi-layers":
                return 110

    return 0


def search_intent_overlay(self, intent, payload):
    """Expand and merge retrieval candidates, then rank topic-specific sections."""

    context = _previous_context(payload.question, intent)
    expansions = _topic_expansions(intent, context, payload.language)

    variants = [intent]

    if context:
        variants.append(f"{context} {intent}")

    for expansion in expansions:
        variants.append(f"{context} {intent} {expansion}".strip())

    variants = list(dict.fromkeys(variants))

    merged: dict[str, dict[str, Any]] = {}

    for query in variants:
        results = self.retriever.search(
            query,
            language=payload.language,
            top_k=max(5, getattr(self, "top_k", 5)),
            course_id=payload.course_id,
            lesson_id=payload.lesson_id,
        )

        for candidate in results:
            chunk_id = candidate.get("chunkId")
            if not chunk_id:
                continue

            if chunk_id not in merged:
                merged[chunk_id] = deepcopy(candidate)
                continue

            current = merged[chunk_id]

            current_terms = set(current.get("matchedQueryTerms") or [])
            new_terms = set(candidate.get("matchedQueryTerms") or [])
            current["matchedQueryTerms"] = sorted(current_terms | new_terms)

            if float(candidate.get("bm25Score") or 0) > float(current.get("bm25Score") or 0):
                current["bm25Score"] = candidate.get("bm25Score")
                current["contextBoost"] = candidate.get("contextBoost", 0)
                current["contextBoostReasons"] = candidate.get("contextBoostReasons", [])

    markers = extract_explicit_technical_markers_overlay(intent)

    for candidate in merged.values():
        text = " ".join((
            str(candidate.get("heading", "")),
            str(candidate.get("body", "")),
        ))

        terms = list(candidate.get("matchedQueryTerms") or [])

        # Add a technical marker only if the approved evidence itself contains it.
        for marker in markers:
            if re.search(
                r"(?<![A-Za-z0-9])" + re.escape(marker) + r"(?![A-Za-z0-9])",
                text,
                re.IGNORECASE,
            ):
                terms.append(marker)

        candidate["matchedQueryTerms"] = list(dict.fromkeys(terms))

    ranked = sorted(
        merged.values(),
        key=lambda candidate: (
            _section_priority(intent, candidate),
            float(candidate.get("bm25Score") or 0)
            + float(candidate.get("contextBoost") or 0),
            len(candidate.get("matchedQueryTerms") or []),
        ),
        reverse=True,
    )

    return ranked[:15]


# ------------------------------------------------------------------
# Answer completeness guard
# ------------------------------------------------------------------

def _has_any(text: str, patterns: tuple[str, ...]) -> bool:
    return any(re.search(pattern, text, re.IGNORECASE) for pattern in patterns)


def answer_coverage_failure(
    question: str,
    answer: str,
    language: str,
) -> str | None:
    """Conservatively reject incomplete answers to known compound topics."""

    q = question.casefold()
    a = answer.casefold()

    asks_osi_seven = (
        bool(re.search(r"\bosi\b", q))
        and bool(re.search(r"\bseven\b|\b7\b|سبع", q))
    )

    if asks_osi_seven:
        layer_groups = (
            (r"\bphysical\b", r"الفيزيائية"),
            (r"\bdata[\s-]*link\b", r"ربط البيانات"),
            (r"\bnetwork\b", r"طبقة الشبكة"),
            (r"\btransport\b", r"طبقة النقل"),
            (r"\bsession\b", r"الجلسة"),
            (r"\bpresentation\b", r"طبقة العرض"),
            (r"\bapplication\b", r"طبقة التطبيق"),
        )

        if not all(_has_any(a, group) for group in layer_groups):
            return "incomplete_osi_layer_coverage"

    asks_tcpip = (
        bool(re.search(r"\btcp\s*/\s*ip\b", q))
        and bool(re.search(
            r"group|map|relat|four|4|layers|طبقات|أربع|اربع|يقسم|يجمع|ترتبط",
            q,
            re.IGNORECASE,
        ))
    )

    if asks_tcpip:
        groups = (
            (r"\bapplication\b", r"التطبيق"),
            (r"\btransport\b", r"النقل"),
            (r"\binternet\b", r"الإنترنت", r"الانترنت"),
            (r"\blink\b", r"الوصلة", r"طبقة الرابط"),
        )

        if not all(_has_any(a, group) for group in groups):
            return "incomplete_tcp_ip_layer_coverage"

        if _is_mapping(question) and not _is_mapping(answer):
            return "incomplete_osi_tcp_ip_mapping"

    asks_remote_arp = bool(re.search(r"\barp\b", q)) and _is_remote(question)

    if asks_remote_arp:
        if not re.search(r"\barp\b", a):
            return "incomplete_arp_coverage"

        if not re.search(r"\bmac\b", a):
            return "incomplete_arp_mac_resolution"

        if not re.search(
            r"next[- ]hop|default gateway|router|gateway|"
            r"القفزة التالية|البوابة الافتراضية|الموجّه|الموجه",
            a,
            re.IGNORECASE,
        ):
            return "incomplete_remote_next_hop_coverage"

    return None


def _abstention_text(language: str) -> str:
    if language == "ar":
        return (
            "لا أستطيع تقديم إجابة مكتملة وموثوقة من الأدلة المعتمدة المتاحة. "
            "يرجى تقسيم السؤال أو اختيار موضوع محدد."
        )

    return (
        "I cannot provide a complete, reliable answer from the approved "
        "evidence available. Please narrow or split the question."
    )


def finalize_with_completeness(request, model_output):
    result = _BASE_FINALIZE(request, model_output)

    if result.get("status") != "heuristic_checks_passed":
        return result

    failure = answer_coverage_failure(
        request.question,
        result.get("answerText", ""),
        request.language,
    )

    result = dict(result)
    checks = dict(result.get("checks") or {})

    if failure:
        result.update({
            "status": "abstained",
            "reason": failure,
            "answerText": _abstention_text(request.language),
            "claims": [],
            "citations": [],
        })
        checks["answerCompleteness"] = "failed"
    else:
        checks["answerCompleteness"] = "passed"

    result["checks"] = checks
    return result


# ------------------------------------------------------------------
# Prompt additions for complete, evidence-grounded answers
# ------------------------------------------------------------------

def build_messages_overlay(request):
    messages = _BASE_BUILD_MESSAGES(request)

    question = request.question
    language = request.language
    system = messages[0]["content"]

    has_osi_tcpip = (
        re.search(r"\bOSI\b", question, re.IGNORECASE)
        and re.search(r"\bTCP\s*/\s*IP\b", question, re.IGNORECASE)
    )

    if has_osi_tcpip:
        if language == "ar":
            system += (
                "\nمتطلبات اكتمال إلزامية لهذا السؤال: "
                "اذكر طبقات OSI السبع كاملة وبالترتيب: الفيزيائية، "
                "ربط البيانات، الشبكة، النقل، الجلسة، العرض، التطبيق. "
                "ثم اذكر طبقات TCP/IP الأربع: التطبيق، النقل، الإنترنت، الوصلة. "
                "اشرح العلاقة التقريبية بين النموذجين، ولا تكتفِ بوصف OSI. "
                "استخدم دليل osi-layers ودليل tcp-ip ودليل mapping كلٌ في موضعه. "
                "إذا لم تدعم الأدلة أي جزء، امتنع عن تقديم إجابة ناقصة."
            )
        else:
            system += (
                "\nMandatory completeness requirements: list all seven OSI layers "
                "in order, then all four TCP/IP layers (Application, Transport, "
                "Internet, Link), and explain the approximate relationship between "
                "the models. Use the osi-layers, tcp-ip, and mapping evidence for "
                "their respective claims. Do not return a partial answer."
            )

    if re.search(r"\barp\b", question, re.IGNORECASE) and _is_remote(question):
        if language == "ar":
            system += (
                "\nمتطلبات ARP والشبكة البعيدة: وضح أن التوجيه يختار القفزة التالية، "
                "وأن ARP يحل MAC الخاص بالواجهة المحلية للموجّه، وليس الجهاز البعيد. "
                "احتفظ بعنوان IP للوجهة البعيدة كوجهة لحزمة IP. "
                "استخدم دليل purpose لتفسير ARP ودليل remote-subnet لقاعدة القفزة التالية. "
                "إذا جمعت القاعدتين في ادعاء واحد، اربط الادعاء بكلا الدليلين."
            )
        else:
            system += (
                "\nARP remote-subnet completeness: explain that routing selects the "
                "next hop and ARP resolves the MAC of the router's local interface, "
                "not the remote host. The remote IPv4 address remains the IP packet "
                "destination. Use the purpose evidence for ARP and remote-subnet "
                "evidence for the next-hop rule. A combined claim must cite both chunks."
            )

    messages[0]["content"] = system
    return messages


# ------------------------------------------------------------------
# Deterministic IPv4 subnet calculator
# ------------------------------------------------------------------

def calculate_ipv4_subnet(cidr: str) -> dict[str, Any]:
    interface = ipaddress.ip_interface(cidr)

    if not isinstance(interface, ipaddress.IPv4Interface):
        raise ValueError("Only IPv4 CIDR notation is supported")

    network = interface.network
    prefix = network.prefixlen
    total = network.num_addresses

    if prefix == 32:
        first = last = interface.ip
        broadcast = None
        usable_count = 1
        special = "host_route_32"

    elif prefix == 31:
        first = network.network_address
        last = network.broadcast_address
        broadcast = None
        usable_count = 2
        special = "point_to_point_31"

    else:
        first = network.network_address + 1
        last = network.broadcast_address - 1
        broadcast = str(network.broadcast_address)
        usable_count = max(0, total - 2)
        special = None

    address_usable = (
        True if prefix >= 31
        else interface.ip not in (
            network.network_address,
            network.broadcast_address,
        )
    )

    return {
        "inputCidr": str(interface),
        "interfaceAddress": str(interface.ip),
        "prefixLength": prefix,
        "subnetMask": str(network.netmask),
        "wildcardMask": str(network.hostmask),
        "networkAddress": str(network.network_address),
        "broadcastAddress": broadcast,
        "firstUsableHost": str(first),
        "lastUsableHost": str(last),
        "usableHostRange": (
            str(first) if first == last else f"{first} - {last}"
        ),
        "totalAddressCount": total,
        "usableHostCount": usable_count,
        "interfaceAddressUsable": address_usable,
        "specialCase": special,
    }


def _subnet_request(question: str):
    if not _SUBNET_TRIGGER.search(question):
        return None

    matches = list(_SUBNET_INPUT.finditer(question))

    if not matches:
        return None

    if len(matches) != 1:
        return {"error": "multiple_ipv4_cidrs"}

    cidr = f"{matches[0].group(1)}/{matches[0].group(2)}"

    try:
        return {"calculation": calculate_ipv4_subnet(cidr)}
    except ValueError:
        return {
            "error": "invalid_ipv4_cidr",
            "input": cidr,
        }


def _calculation_response(payload, calculation_request):
    error = calculation_request.get("error")

    if error:
        if payload.language == "ar":
            message = (
                "تعذر إجراء الحساب. تأكد من صحة عنوان IPv4 وطول البادئة "
                "(من /0 إلى /32)، واستخدم عنوان شبكة فرعية واحدًا في كل طلب."
            )
        else:
            message = (
                "The calculation could not be completed. Check that the IPv4 "
                "address is valid, the prefix is between /0 and /32, and the "
                "request contains exactly one CIDR network."
            )

        result = None
        status_value = "abstained"
        reason = error

    else:
        result = calculation_request["calculation"]
        status_value = "deterministic_calculation"
        reason = None

        if payload.language == "ar":
            broadcast = (
                result["broadcastAddress"]
                if result["broadcastAddress"] is not None
                else "لا يوجد عنوان بث منفصل لهذه البادئة"
            )
            message = (
                "تم حساب شبكة IPv4 باستخدام محرك حساب حتمي.\n\n"
                f"عنوان الواجهة: {result['interfaceAddress']}/{result['prefixLength']}\n"
                f"قناع الشبكة: {result['subnetMask']}\n"
                f"عنوان الشبكة: {result['networkAddress']}\n"
                f"عنوان البث: {broadcast}\n"
                f"نطاق المضيفين: {result['usableHostRange']}\n"
                f"عدد العناوين القابلة للاستخدام: {result['usableHostCount']}\n"
                f"إجمالي العناوين: {result['totalAddressCount']}"
            )
        else:
            broadcast = (
                result["broadcastAddress"]
                if result["broadcastAddress"] is not None
                else "Not applicable as a separate broadcast address"
            )
            message = (
                "IPv4 subnet calculation (deterministic Python arithmetic):\n\n"
                f"Interface: {result['interfaceAddress']}/{result['prefixLength']}\n"
                f"Subnet mask: {result['subnetMask']}\n"
                f"Network address: {result['networkAddress']}\n"
                f"Broadcast address: {broadcast}\n"
                f"Usable host range: {result['usableHostRange']}\n"
                f"Usable host count: {result['usableHostCount']}\n"
                f"Total address count: {result['totalAddressCount']}"
            )

        if result and result["specialCase"] == "point_to_point_31":
            message += (
                "\n\nSpecial case: /31 point-to-point prefix; "
                "both addresses are usable."
            )
        elif result and result["specialCase"] == "host_route_32":
            message += (
                "\n\nSpecial case: /32 host route; "
                "there is one address and no separate host range."
            )

    return {
        "language": payload.language,
        "status": status_value,
        "reason": reason,
        "answerText": message,
        "claims": [],
        "citations": [],
        "calculation": result,
        "calculationEngine": "python-ipaddress",
        "checks": {
            "ipv4Parsing": "passed" if result else "not_passed",
            "prefixValidation": "passed" if result else "not_passed",
            "subnetArithmetic": "passed" if result else "not_passed",
            "semanticEntailment": "not_performed",
        },
        "contentVersion": payload.content_version,
        "knowledgeBaseReleaseId": payload.knowledge_base_release_id,
        "model": "python-ipaddress",
        "finishReason": "deterministic_calculation" if result else "invalid_input",
        "studentFacingEligible": False,
        "semanticEntailment": "not_performed",
        "evidenceGate": {
            "decision": "NOT_REQUIRED_FOR_DETERMINISTIC_ARITHMETIC",
            "reason": "calculation_is_not_model_generated",
        },
        "retrieval": {
            "corpus": "deterministic_ipv4_calculator",
            "candidateCount": 0,
            "intentCount": 1,
            "selectedEvidenceCount": 0,
        },
        "integrationStatus": "development_preview_only",
        "previewOnly": True,
    }


async def preview_with_calculator(self, payload):
    calculation_request = _subnet_request(payload.question)

    if calculation_request is not None:
        return _calculation_response(payload, calculation_request)

    return await _BASE_PREVIEW(self, payload)


# ------------------------------------------------------------------
# Install before app.main imports the orchestrator into the app factory
# ------------------------------------------------------------------

def install_preview_overlay() -> None:
    global _INSTALLED

    if _INSTALLED:
        return

    intent_splitter.split_question_into_intents = (
        split_question_into_intents_overlay
    )
    orchestrator.split_question_into_intents = (
        split_question_into_intents_overlay
    )

    orchestrator.UnifiedTutorOrchestrator._search_intent = (
        search_intent_overlay
    )
    orchestrator.build_n5_04_messages = build_messages_overlay
    orchestrator.finalize_generation_output = finalize_with_completeness
    orchestrator.UnifiedTutorOrchestrator.preview = preview_with_calculator

    gate.normalize_anchor_terms = normalize_anchor_terms_overlay
    gate.extract_explicit_technical_markers = (
        extract_explicit_technical_markers_overlay
    )

    _INSTALLED = True

# ================================================================
# Final hardening: CIDR punctuation and evidence-grounded OSI answer
# ================================================================

# Allow a CIDR token to end immediately before sentence punctuation.
# The previous expression rejected a CIDR followed by a final period.
_SUBNET_INPUT = re.compile(
    r"(?<![A-Za-z0-9.])"
    r"((?:\d{1,3}\.){3}\d{1,3})\s*/\s*(\d{1,2})"
    r"(?=$|[\s,;:!?)}\]]|\.(?=\s|$|[)\]]))"
)


def _grounded_osi_tcpip_fallback(self, payload, original_result):
    """Compose complete bilingual comparison claims from the three approved KB chunks."""

    from app.schemas import GenerateDraftRequest
    import json

    language = payload.language

    if language == "ar":
        expected_sections = [
            "osi-layers",
            "tcp-ip",
            "mapping",
        ]

        claim_texts = [
            (
                "يتكون النموذج المرجعي OSI من سبع طبقات، من الأدنى إلى الأعلى: "
                "الطبقة الفيزيائية، طبقة ربط البيانات، طبقة الشبكة، طبقة النقل، "
                "طبقة الجلسة، طبقة العرض، وطبقة التطبيق."
            ),
            (
                "تعتمد قاعدة المعرفة نموذج TCP/IP المكوّن من أربع طبقات: "
                "التطبيق (Application)، النقل (Transport)، "
                "الإنترنت (Internet)، والوصلة (Link)."
            ),
            (
                "الربط بين النموذجين تقريبي ومفاهيمي: تُجمع طبقات OSI الثلاث العليا، "
                "وهي التطبيق والعرض والجلسة، تحت طبقة التطبيق في TCP/IP، "
                "ولا يعني ذلك وجود تطابق حرفي واحد لواحد بين الطبقات."
            ),
        ]
    else:
        expected_sections = [
            "osi-layers",
            "tcp-ip",
            "mapping",
        ]

        claim_texts = [
            (
                "The OSI reference model has seven layers, from lowest to highest: "
                "Physical, Data Link, Network, Transport, Session, Presentation, "
                "and Application."
            ),
            (
                "This Knowledge Base uses a four-layer TCP/IP model: "
                "Application, Transport, Internet, and Link."
            ),
            (
                "The mapping is approximate and conceptual: the OSI Application, "
                "Presentation, and Session functions are grouped under the TCP/IP "
                "Application layer; this is not a one-to-one equivalence."
            ),
        ]

    intents = split_question_into_intents_overlay(payload.question)

    if len(intents) != 3:
        return original_result

    selected = []

    for intent, expected_section in zip(intents, expected_sections):
        candidates = search_intent_overlay(self, intent, payload)

        candidate = next(
            (
                item for item in candidates
                if item.get("sectionId") == expected_section
                and item.get("language") == language
                and item.get("approvalStatus") == "approved"
                and item.get("releaseId") == self.retriever.release_id
            ),
            None,
        )

        if candidate is None:
            return original_result

        decision = self.retriever.evidence_decision(
            intent,
            [candidate],
            language=language,
        )

        if decision.decision != gate.DECISION_FOUND:
            return original_result

        selected.append(candidate)

    evidence = [
        self.retriever.to_evidence_chunk(candidate)
        for candidate in selected
    ]

    generation_request = GenerateDraftRequest(
        language=payload.language,
        question=payload.question,
        content_version=payload.content_version,
        knowledge_base_release_id=payload.knowledge_base_release_id,
        course_id=payload.course_id,
        lesson_id=payload.lesson_id,
        evidence=evidence,
    )

    model_output = json.dumps(
        {
            "abstain": False,
            "claims": [
                {
                    "text": text,
                    "evidenceChunkIds": [candidate["chunkId"]],
                }
                for text, candidate in zip(claim_texts, selected)
            ],
        },
        ensure_ascii=False,
    )

    finalized = finalize_with_completeness(
        generation_request,
        model_output,
    )

    # A fallback is accepted only if the original finalizer and
    # the completeness guard both pass.
    if finalized.get("status") != "heuristic_checks_passed":
        return original_result

    finalized.update({
        "contentVersion": payload.content_version,
        "knowledgeBaseReleaseId": payload.knowledge_base_release_id,
        "model": "approved-kb-grounded-template",
        "finishReason": "grounded_template",
        "evidenceGate": original_result.get("evidenceGate"),
        "retrieval": {
            **(original_result.get("retrieval") or {}),
            "selectedChunkId": selected[0]["chunkId"],
            "selectedChunkIds": [
                item["chunkId"] for item in selected
            ],
            "selectedEvidenceCount": len(evidence),
            "intentCount": 3,
            "groundedFallback": True,
        },
        "integrationStatus": "development_preview_only",
        "studentFacingEligible": False,
        "semanticEntailment": "not_performed",
        "previewOnly": True,
    })

    return finalized


async def preview_with_calculator(self, payload):
    calculation_request = _subnet_request(payload.question)

    if calculation_request is not None:
        return _calculation_response(payload, calculation_request)

    result = await _BASE_PREVIEW(self, payload)

    # Repair only the known incomplete OSI/TCP-IP comparison.
    # Never use this fallback for unrelated answers.
    has_osi_tcpip = (
        re.search(r"\bOSI\b", payload.question, re.IGNORECASE)
        and re.search(r"\bTCP\s*/\s*IP\b", payload.question, re.IGNORECASE)
    )

    if (
        has_osi_tcpip
        and result.get("status") == "abstained"
        and str(result.get("reason", "")).startswith("incomplete_")
    ):
        return _grounded_osi_tcpip_fallback(
            self,
            payload,
            result,
        )

    return result
