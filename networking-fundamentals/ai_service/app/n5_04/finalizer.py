from __future__ import annotations

import ipaddress
import json
import math
import re
from typing import Any


_TOKEN_RE = re.compile(r"[A-Za-z0-9]+(?:[./:_-][A-Za-z0-9]+)*|[\u0600-\u06FF]+")
_TECH_MARKER_RE = re.compile(
    r"(?<![\w])(?:[A-Z][A-Z0-9]{1,}(?:[./-][A-Z0-9]+)*|"
    r"\d+(?:\.\d+)+[A-Z]*(?:/[A-Z0-9]+)?|(?:\d{1,3}\.){3}\d{1,3}(?:/\d{1,2})?)(?![\w])"
)

_EN_STOP = {
    "a", "an", "and", "are", "as", "at", "be", "by", "can", "for", "from",
    "has", "in", "is", "it", "of", "on", "or", "that", "the", "their", "this",
    "to", "use", "used", "using", "with", "when", "which", "will",
}
_AR_STOP = {
    "في", "من", "على", "إلى", "الى", "عن", "أن", "إن", "هو", "هي", "هذا",
    "هذه", "ذلك", "تلك", "و", "أو", "ثم", "مع", "كما", "قد", "يمكن", "يتم",
    "لدى", "عند", "بين", "التي", "الذي", "ما", "لا", "كل",
}


class _RejectOutput(Exception):
    pass


def _get(obj: Any, snake: str, camel: str | None = None, default: Any = None) -> Any:
    if hasattr(obj, snake):
        return getattr(obj, snake)
    if camel and hasattr(obj, camel):
        return getattr(obj, camel)
    if isinstance(obj, dict):
        if snake in obj:
            return obj[snake]
        if camel and camel in obj:
            return obj[camel]
    return default


def _localized_abstention(language: str) -> str:
    if language == "ar":
        return (
            "لا أستطيع الإجابة عن السؤال بثقة اعتمادًا على المواد المعتمدة المتاحة حاليًا. "
            "جرّب السؤال عن موضوع مغطّى في المحتوى."
        )
    return (
        "I cannot answer this confidently from the approved materials currently available. "
        "Try asking about a topic covered in the learning content."
    )


def _tokens(text: str, language: str) -> set[str]:
    stop = _AR_STOP if language == "ar" else _EN_STOP
    return {token.casefold() for token in _TOKEN_RE.findall(text) if token.casefold() not in stop}


def _verified_source(ref: Any) -> bool:
    status = _get(ref, "review_status", "reviewStatus", "")
    return isinstance(status, str) and status.casefold().startswith("verified")


def _evidence_map(request: Any) -> dict[str, Any]:
    evidence = _get(request, "evidence", default=[]) or []
    result: dict[str, Any] = {}
    for chunk in evidence:
        chunk_id = _get(chunk, "chunk_id", "chunkId")
        if not chunk_id or chunk_id in result:
            raise _RejectOutput("evidence_chunk_ids_missing_or_duplicated")
        language = _get(chunk, "language")
        if language != _get(request, "language"):
            raise _RejectOutput("evidence_language_mismatch")
        refs = _get(chunk, "source_refs", "sourceRefs", []) or []
        if not refs or any(not _verified_source(ref) for ref in refs):
            raise _RejectOutput("unverified_source_reference")
        result[chunk_id] = chunk
    return result


_IPV4_LITERAL = r"(?:\d{1,3}\.){3}\d{1,3}"


def _capture_labelled_ipv4(question: str, labels: tuple[str, ...]) -> str | None:
    """Extract an IPv4 value only when it follows an explicit scenario label."""
    for label in labels:
        match = re.search(
            rf"(?:{label})\s*(?:(?:is|هو|هي)\s*)?[:=]?\s*({_IPV4_LITERAL})(?!\.\d|[A-Za-z0-9_])",
            question,
            flags=re.IGNORECASE,
        )
        if match:
            return match.group(1)
    return None


def _remote_subnet_arp_scenario(
    request: Any,
    evidence: dict[str, Any],
) -> dict[str, str] | None:
    """Recognize only explicit host/mask/destination/default-gateway examples.

    This is deliberately conservative. It does not infer roles from an arbitrary
    sequence of IP literals and it does not add any facts to the frozen KB.
    """
    question = _get(request, "question", default="")
    if not isinstance(question, str) or not question:
        return None

    evidence_text = "\n".join(
        f"{_get(chunk, 'heading', default='')}\n{_get(chunk, 'body', default='')}"
        for chunk in evidence.values()
    )
    has_arp_evidence = bool(re.search(r"\bARP\b", evidence_text, re.IGNORECASE))
    has_next_hop_rule = bool(
        re.search(r"next hop|القفزة التالية", evidence_text, re.IGNORECASE)
    )
    if not (has_arp_evidence and has_next_hop_rule):
        return None

    host_text = _capture_labelled_ipv4(
        question,
        (
            r"(?:جهاز|المضيف|الواجهة)\s+(?:عنوانه|عنوان\s+IP\s+الخاص\s+به)",
            r"(?:device|host|interface)\s+(?:IP\s+)?address",
        ),
    )
    mask_text = _capture_labelled_ipv4(
        question,
        (
            r"قناع\s+الشبكة(?:\s+الفرعية)?",
            r"(?:subnet\s+mask|netmask)",
        ),
    )
    destination_text = _capture_labelled_ipv4(
        question,
        (
            r"(?:إلى|الى)",
            r"(?:destination(?:\s+IP(?:\s+address)?)?|to)",
        ),
    )
    gateway_text = _capture_labelled_ipv4(
        question,
        (
            r"البوابة\s+الافتراضية",
            r"default\s+gateway",
        ),
    )
    if not all((host_text, mask_text, destination_text, gateway_text)):
        return None

    try:
        host = ipaddress.IPv4Address(host_text)
        mask = ipaddress.IPv4Address(mask_text)
        destination = ipaddress.IPv4Address(destination_text)
        gateway = ipaddress.IPv4Address(gateway_text)
        network = ipaddress.IPv4Network(f"{host}/{mask}", strict=False)
    except ValueError:
        return None

    # Only enable this special check for an unambiguous remote destination
    # and a default gateway on the sender's local subnet.
    if host not in network or gateway not in network or destination in network:
        return None
    if host in (network.network_address, network.broadcast_address):
        return None
    if gateway in (network.network_address, network.broadcast_address):
        return None
    if len({host, destination, gateway}) != 3:
        return None

    return {
        "host": str(host),
        "mask": str(mask),
        "destination": str(destination),
        "next_hop": str(gateway),
        "network": str(network),
    }


def _claim_has_arp_mac_context(text: str) -> bool:
    return bool(
        re.search(r"\bARP\b", text, re.IGNORECASE)
        and re.search(r"\bMAC\b|عنوان\s+MAC", text, re.IGNORECASE)
    )


def _claim_assigns_remote_destination_as_arp_target(
    text: str,
    destination: str,
) -> bool:
    """Catch explicit 'MAC of destination IP' claims in Arabic or English."""
    ip = re.escape(destination)
    patterns = (
        # Arabic: "MAC الخاص بالعنوان 8.8.8.8" / "عنوان MAC للعنوان ..."
        rf"(?:الـ?\s*)?MAC(?:\s+address)?\s*.{{0,45}}(?:الخاص\s+ب(?:ال)?عنوان|الخاصة\s+ب(?:ال)?عنوان|للعنوان|لـ)\s*{ip}(?!\.\d|[A-Za-z0-9_])",
        rf"عنوان\s+MAC.{{0,45}}(?:المقابل\s+ل?عنوان|الخاص\s+ب(?:ال)?عنوان|للعنوان)\s*{ip}(?!\.\d|[A-Za-z0-9_])",
        # English: "MAC address of/for 8.8.8.8".
        rf"(?:MAC(?:\s+address)?|physical\s+address).{{0,45}}(?:of|for|belonging\s+to)\s*{ip}(?!\.\d|[A-Za-z0-9_])",
    )
    return any(re.search(pattern, text, re.IGNORECASE) for pattern in patterns)


def _validate_remote_subnet_arp_claims(
    claims: list[dict[str, Any]],
    scenario: dict[str, str],
) -> None:
    """Ensure an explicit remote-subnet example names its local ARP next hop."""
    expected_target = scenario["next_hop"]
    remote_destination = scenario["destination"]

    if any(
        _claim_has_arp_mac_context(claim["text"])
        and _claim_assigns_remote_destination_as_arp_target(
            claim["text"], remote_destination
        )
        for claim in claims
    ):
        raise _RejectOutput("incorrect_arp_next_hop")

    expected_target_is_stated = any(
        _claim_has_arp_mac_context(claim["text"])
        and expected_target in claim["text"]
        for claim in claims
    )
    if not expected_target_is_stated:
        raise _RejectOutput("missing_expected_arp_next_hop")


def _parse_payload(raw: str) -> dict[str, Any]:
    if not isinstance(raw, str) or not raw.strip():
        raise _RejectOutput("empty_model_output")
    try:
        payload = json.loads(raw)
    except (json.JSONDecodeError, TypeError) as exc:
        raise _RejectOutput("invalid_json") from exc
    if not isinstance(payload, dict) or set(payload) != {"abstain", "claims"}:
        raise _RejectOutput("invalid_top_level_shape")
    if not isinstance(payload["abstain"], bool) or not isinstance(payload["claims"], list):
        raise _RejectOutput("invalid_top_level_types")
    if payload["abstain"]:
        if payload["claims"]:
            raise _RejectOutput("abstention_must_not_include_claims")
        return payload
    if not 1 <= len(payload["claims"]) <= 8:
        raise _RejectOutput("claim_count_out_of_range")
    return payload


def _validate_claim(
    text: Any,
    chunk_ids: Any,
    evidence: dict[str, Any],
    language: str,
    *,
    scenario_ip_markers: set[str] | None = None,
) -> list[str]:
    if not isinstance(text, str) or not text.strip() or len(text) > 1000:
        raise _RejectOutput("invalid_claim_text")
    if not isinstance(chunk_ids, list) or not 1 <= len(chunk_ids) <= 5:
        raise _RejectOutput("claim_requires_evidence_chunk_ids")
    if any(not isinstance(item, str) or item not in evidence for item in chunk_ids):
        raise _RejectOutput("unknown_evidence_chunk_id")
    if len(set(chunk_ids)) != len(chunk_ids):
        raise _RejectOutput("duplicate_evidence_chunk_id")

    evidence_text = "\n".join(
        f"{_get(evidence[cid], 'heading', default='')}\n{_get(evidence[cid], 'body', default='')}"
        for cid in chunk_ids
    )
    claim_markers = {m.casefold() for m in _TECH_MARKER_RE.findall(text)}
    evidence_markers = {m.casefold() for m in _TECH_MARKER_RE.findall(evidence_text)}
    # IPv4 literals may be repeated from the learner's explicitly labelled
    # scenario only when the frozen evidence supports the remote-subnet/ARP rule.
    supported_markers = evidence_markers | (scenario_ip_markers or set())
    if not claim_markers.issubset(supported_markers):
        raise _RejectOutput("unsupported_technical_marker")

    claim_tokens = _tokens(text, language)
    evidence_tokens = _tokens(evidence_text, language)
    if not claim_tokens:
        raise _RejectOutput("claim_has_no_checkable_terms")
    overlap_count = len(claim_tokens & evidence_tokens)
    required = max(1, math.ceil(len(claim_tokens) * 0.30))
    if len(claim_tokens) >= 3:
        required = max(2, required)
    if overlap_count < required:
        raise _RejectOutput("insufficient_lexical_support")
    return chunk_ids


def finalize_generation_output(request: Any, model_output: str) -> dict[str, Any]:
    """Validate structure, evidence linkage, markers, and lexical overlap.

    This is a conservative heuristic gate, not a semantic entailment model.
    The returned object is still internal and is never student-facing by itself.
    """
    language = _get(request, "language", default="en")
    base = {
        "language": language,
        "studentFacingEligible": False,
        "semanticEntailment": "not_performed",
    }
    try:
        evidence = _evidence_map(request)
        payload = _parse_payload(model_output)
        scenario = _remote_subnet_arp_scenario(request, evidence)
        # Only the remote destination and the calculated next-hop address
        # may be repeated in claims; host and mask remain calculation inputs.
        scenario_ip_markers = (
            {scenario["destination"], scenario["next_hop"]}
            if scenario
            else set()
        )
        if payload["abstain"]:
            return {
                **base,
                "status": "abstained",
                "reason": "model_abstained",
                "answerText": _localized_abstention(language),
                "claims": [],
                "citations": [],
            }

        prepared_claims: list[dict[str, Any]] = []
        used_source_ids: dict[str, dict[str, Any]] = {}
        for claim in payload["claims"]:
            if not isinstance(claim, dict) or set(claim) != {"text", "evidenceChunkIds"}:
                raise _RejectOutput("invalid_claim_shape")
            chunk_ids = _validate_claim(
                claim["text"],
                claim["evidenceChunkIds"],
                evidence,
                language,
                scenario_ip_markers=scenario_ip_markers,
            )
            claim_source_ids: list[str] = []
            for chunk_id in chunk_ids:
                chunk = evidence[chunk_id]
                refs = _get(chunk, "source_refs", "sourceRefs", []) or []
                for ref in refs:
                    source_id = _get(ref, "source_id", "sourceId")
                    if not source_id:
                        raise _RejectOutput("source_id_missing")
                    normalized = {
                        "sourceId": source_id,
                        "title": _get(ref, "title", default=""),
                        "url": _get(ref, "url", default=""),
                        "relevantSections": _get(ref, "relevant_sections", "relevantSections", ""),
                    }
                    if source_id in used_source_ids and used_source_ids[source_id] != normalized:
                        raise _RejectOutput("conflicting_source_metadata")
                    used_source_ids[source_id] = normalized
                    if source_id not in claim_source_ids:
                        claim_source_ids.append(source_id)
            prepared_claims.append(
                {
                    "text": claim["text"].strip(),
                    "evidenceChunkIds": chunk_ids,
                    "sourceIds": claim_source_ids,
                }
            )

        if scenario:
            _validate_remote_subnet_arp_claims(prepared_claims, scenario)

        citations: list[dict[str, Any]] = []
        source_to_citation: dict[str, str] = {}
        for index, (source_id, source) in enumerate(used_source_ids.items(), start=1):
            citation_id = f"S{index}"
            source_to_citation[source_id] = citation_id
            citations.append({"citationId": citation_id, **source})

        for claim in prepared_claims:
            claim["citationIds"] = [source_to_citation[sid] for sid in claim["sourceIds"]]

        answer_parts = []
        for claim in prepared_claims:
            suffix = " ".join(f"[{cid}]" for cid in claim["citationIds"])
            answer_parts.append(f"{claim['text']} {suffix}".strip())

        return {
            **base,
            "status": "heuristic_checks_passed",
            "reason": None,
            "answerText": "\n\n".join(answer_parts),
            "claims": prepared_claims,
            "citations": citations,
            "checks": {
                "jsonSchema": "passed",
                "chunkLinkage": "passed",
                "verifiedSourceProvenance": "passed",
                "technicalMarkerPresence": "passed",
                "lexicalOverlap": "passed",
                "semanticEntailment": "not_performed",
            },
        }
    except _RejectOutput as exc:
        return {
            **base,
            "status": "abstained",
            "reason": str(exc),
            "answerText": _localized_abstention(language),
            "claims": [],
            "citations": [],
        }
