#!/usr/bin/env python3
"""N5 Evidence Sufficiency Gate v2 — conservative, provenance-checked candidate gate.

A positive decision means candidate evidence exists for downstream answer validation.
It does NOT mean the answer is fully supported or safe to generate unchecked.
"""
from __future__ import annotations
from dataclasses import dataclass, asdict, field
from typing import Any, Iterable, Mapping, Sequence
from pathlib import Path
import sys, re

_ENGINE_DIR = Path(__file__).resolve().parent / "engine"
sys.path.insert(0, str(_ENGINE_DIR))
from n5_knowledge_ingestion_v2 import normalize_text

# The retrieval engine's broad tokenization is deliberately not changed here.
# The Gate performs a stricter second-pass normalization so Arabic punctuation
# and punctuation-attached words cannot become independent evidence anchors.
_TOKEN_RE = re.compile(
    r"(?:\d{1,3}(?:\.\d{1,3}){3}(?:/\d{1,2})?)"
    r"|(?:/[0-9]{1,2})"
    r"|(?:[a-z0-9]+(?:[./:+-][a-z0-9]+)*)"
    r"|(?:[\u0621-\u064A]+)",
    re.IGNORECASE,
)

GENERIC_TERMS_EN = set("""
explain describes describe validate suite route local broadcast segment network process
operation access like use uses used using tell show discuss what why which where when
how does do did can could should would be is are was were been being the a an and or
but to of in on at for from by with as it its that this these those then than if after
before during into over under between about one two six records record negative-cache
rules rule security configuration configured describe independent prioritization
prioritize timers timer lease renewal rebinding authentication privacy notification
notifications negotiation establishment allocation interference channel channels markings
marking queuing prioritization domain management
""".split())

GENERIC_TERMS_AR = set("""
شبكة الشبكه الشبكة عنوان العنوان يستخدم تستخدم استخدام اتصال الاتصال علي على الوصلات
الوصلة الوصلات اعداد إعداد التداخل التداخل داخل الحزم الحزمة تمرير العميل عميل تجديد
الايجار الإيجار الربط اعادة إعادة حالات حالة تكوين تبادل قاعدة قواعد كاملة بالكامل
المصادقة تشفير اشعارات إشعارات مراقبة الذي التي الذين اللاتي هو هي هم هن من في على عن
الى إلى ان أن هذا هذه ذلك تلك مع بين بعد قبل خلال كل بعض قد لا لم لن يجب يمكن واحد واحدة
متعدد متعددة مستقلة تشغيل اولويات أولويات اولوية أولوية قيم قيمة تحديد توزيع القنوات
القناة قناة يساعد تقليل نطاق اولى اولا وكيف كيف ماذا لماذا متى اين أين ايه ليه ازاي
وصف الفائدة الهندسية التقنية مثل بدل كله كوحدة الرقم المكتوب الشرطة المائلة
يحدث يتم يتم؟ يستخدم؟ وكيف
""".split())

# A single exact, high-specificity technical anchor is sufficient to admit a
# candidate for post-generation validation. Broad terms such as "network",
# "address", "router", "switch", "forwarding", or "layer" are intentionally
# NOT strong anchors on their own.
STRONG_TECHNICAL_ANCHORS = {
    "osi", "tcp/ip", "tcp", "arp", "ethernet", "lan", "ipv4", "ipv6",
    "cidr", "rfc1918", "vlan", "vlsm", "subnet", "subnetting", "cam",
}

DECISION_FOUND = "CANDIDATE_EVIDENCE_FOUND"
DECISION_ABSTAIN = "ABSTAIN_INSUFFICIENT_EVIDENCE"
DECISION_PARTIAL = "ABSTAIN_PARTIAL_INTENT_COVERAGE"

@dataclass(frozen=True)
class GateDecision:
    decision: str
    reason: str
    language: str
    candidate_chunk_id: str | None
    informative_matched_terms: list[str]
    generic_matched_terms: list[str]
    rare_anchor_terms: list[str]
    source_ids: list[str]
    release_id: str | None
    explicit_technical_markers: list[str] = field(default_factory=list)
    matched_explicit_markers: list[str] = field(default_factory=list)
    requires_post_generation_validation: bool = True

    def to_dict(self) -> dict[str, Any]:
        return asdict(self)

@dataclass(frozen=True)
class MultiIntentDecision:
    decision: str
    reason: str
    total_intents: int
    supported_intents: int
    intent_decisions: list[dict[str, Any]]
    requires_post_generation_validation: bool = True

    def to_dict(self) -> dict[str, Any]:
        return asdict(self)


def normalize_anchor_terms(values: Iterable[Any]) -> list[str]:
    """Normalize terms into letters/digits only; punctuation never survives."""
    output: list[str] = []
    for value in values:
        normalized = normalize_text(str(value))
        output.extend(t for t in _TOKEN_RE.findall(normalized) if t)
    return output


def normalize_document_frequency(raw_df: Mapping[str, int]) -> dict[str, int]:
    """Normalize BM25 term-DF keys for matching against Gate-normalized terms.

    Frequencies are summed conservatively when the engine contains punctuation
    variants that normalize to the same Arabic word.
    """
    normalized: dict[str, int] = {}
    for raw_term, frequency in raw_df.items():
        for term in set(normalize_anchor_terms([raw_term])):
            normalized[term] = normalized.get(term, 0) + int(frequency)
    return normalized



# Explicit technical identifiers in the query act as a topic-consistency guard.
# They are not allowed to become evidence merely because they are rare in a tiny KB.
# The guard applies only to unambiguous protocol/standard acronyms and mixed
# alphanumeric identifiers; broad two-letter terms such as IP/AS are excluded.
_EXPLICIT_TECH_MARKER_RE = re.compile(
    r"(?<![A-Za-z0-9])(?:"
    r"[A-Z]{3,}(?:/[A-Z]{2,})?(?:/[0-9]+)?"  # QUIC, HTTP/3, TCP/IP, RADIUS
    r"|[A-Z][A-Za-z]*[0-9]+"                 # IPv4, SNMPv3, T1
    r"|[0-9]{2,}\.[0-9]+[A-Za-z]?"         # 802.1X
    r")(?![A-Za-z0-9])"
)


def extract_explicit_technical_markers(query: str) -> list[str]:
    """Return unambiguous subject identifiers, excluding illustrative examples."""
    markers: set[str] = set()
    for match in _EXPLICIT_TECH_MARKER_RE.finditer(query):
        raw = match.group(0)
        preceding = query[max(0, match.start() - 40):match.start()]
        # An identifier introduced as an example (e.g. "such as HTTP") is not
        # necessarily the subject whose evidence must be present in the section.
        if re.search(r"(?:\bsuch as|\bfor example|\be\.g\.|\blike|\bincluding|مثل|على سبيل المثال)\s*$", preceding, re.IGNORECASE):
            continue
        markers.update(normalize_anchor_terms([raw.replace("_", " ")]))
    return sorted(markers)

def _verified_source(ref: Any) -> bool:
    if not isinstance(ref, dict):
        return False
    source_id = ref.get("sourceId")
    status = str(ref.get("reviewStatus", "")).strip().casefold()
    return bool(source_id) and status.startswith("verified")


def _candidate_integrity_reason(
    candidate: Mapping[str, Any], *, expected_language: str, expected_release_id: str
) -> str | None:
    if candidate.get("language") != expected_language:
        return "candidate_language_mismatch"
    if candidate.get("releaseId") != expected_release_id:
        return "candidate_release_mismatch"
    if candidate.get("approvalStatus") != "approved":
        return "candidate_not_approved"
    refs = candidate.get("sourceRefs")
    if not isinstance(refs, list) or not refs or not all(_verified_source(ref) for ref in refs):
        return "missing_or_unverified_source_provenance"
    return None


def _anchor_profile(
    candidate: Mapping[str, Any], *, language: str,
    term_document_frequency: Mapping[str, int], corpus_size: int,
    max_medium_df: int, max_rare_df: int,
) -> tuple[list[str], list[str], list[str], list[str]]:
    normalized = sorted(set(normalize_anchor_terms(candidate.get("matchedQueryTerms", []))))
    generic_terms = GENERIC_TERMS_EN if language == "en" else GENERIC_TERMS_AR
    generic = sorted(term for term in normalized if term in generic_terms)
    informative = sorted(
        term for term in normalized
        if term not in generic_terms and not term.isdigit()
        and not re.fullmatch(r"\d+(?:\.\d+)+", term)
    )
    # Unknown DF is not treated as rare. That prevents an incomplete/missing
    # index-statistics input from accidentally weakening the Gate.
    rare = sorted(t for t in informative if 0 < int(term_document_frequency.get(t, 0)) <= max_rare_df)
    medium = sorted(t for t in informative if 0 < int(term_document_frequency.get(t, 0)) <= max_medium_df)
    strong = sorted(set(informative) & STRONG_TECHNICAL_ANCHORS)
    # The caller uses informative + rare; medium is returned internally as the
    # fourth component for a two-anchor discriminative-pair check.
    return informative, generic, rare, medium


def decide_evidence_sufficiency(
    query: str,
    candidates: Iterable[dict[str, Any]],
    *,
    expected_language: str,
    expected_release_id: str,
    term_document_frequency: Mapping[str, int],
    corpus_size: int,
    max_medium_df: int = 15,
    max_rare_df: int = 4,
) -> GateDecision:
    """Evaluate up to top-k retrieved candidates; choose only provenance-valid evidence.

    Pass rule:
      A) one exact high-specificity technical anchor; OR
      B) at least two non-generic matched terms with DF <= max_medium_df,
         including at least one rare term with DF <= max_rare_df.

    No absolute BM25 score threshold is used. Current lesson/course context remains
    boost-only in the existing retrieval engine and is not a hard filter here.
    """
    if expected_language not in {"en", "ar"}:
        raise ValueError("expected_language must be 'en' or 'ar'")
    if not isinstance(query, str) or not query.strip():
        raise ValueError("query must be a non-empty string")
    if corpus_size < 1:
        raise ValueError("corpus_size must be >= 1")
    if max_rare_df < 1 or max_medium_df < max_rare_df:
        raise ValueError("Require 1 <= max_rare_df <= max_medium_df")

    ranked = list(candidates)
    if not ranked:
        return GateDecision(DECISION_ABSTAIN, "no_retrieval_candidates", expected_language,
                            None, [], [], [], [], None)

    reasons: list[str] = []
    for candidate in ranked:
        integrity_reason = _candidate_integrity_reason(
            candidate, expected_language=expected_language,
            expected_release_id=expected_release_id,
        )
        if integrity_reason:
            reasons.append(integrity_reason)
            continue

        explicit_markers = extract_explicit_technical_markers(query)
        candidate_terms = set(normalize_anchor_terms(candidate.get("matchedQueryTerms", [])))
        matched_markers = sorted(set(explicit_markers) & candidate_terms)
        if explicit_markers and not matched_markers:
            reasons.append("explicit_technical_marker_not_present_in_candidate")
            continue

        informative, generic, rare, medium = _anchor_profile(
            candidate, language=expected_language,
            term_document_frequency=term_document_frequency,
            corpus_size=corpus_size, max_medium_df=max_medium_df,
            max_rare_df=max_rare_df,
        )
        strong = sorted(set(informative) & STRONG_TECHNICAL_ANCHORS)
        enough_pair = len(medium) >= 2 and bool(rare)
        if strong or enough_pair:
            refs = candidate.get("sourceRefs", [])
            return GateDecision(
                decision=DECISION_FOUND,
                reason=("single_strong_technical_anchor_with_verified_provenance"
                        if strong else "two_discriminative_anchors_with_verified_provenance"),
                language=expected_language,
                candidate_chunk_id=str(candidate.get("chunkId") or "") or None,
                informative_matched_terms=informative,
                generic_matched_terms=generic,
                rare_anchor_terms=rare,
                source_ids=[str(ref["sourceId"]) for ref in refs],
                release_id=str(candidate.get("releaseId")),
                explicit_technical_markers=explicit_markers,
                matched_explicit_markers=matched_markers,
            )
        reasons.append("insufficient_discriminative_anchor_coverage")

    best = ranked[0]
    raw_terms = best.get("matchedQueryTerms", []) if isinstance(best, dict) else []
    normalized = sorted(set(normalize_anchor_terms(raw_terms)))
    generic_terms = GENERIC_TERMS_EN if expected_language == "en" else GENERIC_TERMS_AR
    generic = sorted(t for t in normalized if t in generic_terms)
    informative = sorted(t for t in normalized if t not in generic_terms and not t.isdigit())
    reason = reasons[0] if reasons and all(r == reasons[0] for r in reasons) else "no_candidate_met_integrity_and_anchor_policy"
    return GateDecision(
        decision=DECISION_ABSTAIN,
        reason=reason,
        language=expected_language,
        candidate_chunk_id=str(best.get("chunkId") or "") or None,
        informative_matched_terms=informative,
        generic_matched_terms=generic,
        rare_anchor_terms=[],
        source_ids=[str(r.get("sourceId")) for r in best.get("sourceRefs", []) if isinstance(r, dict) and r.get("sourceId")],
        release_id=best.get("releaseId"),
        explicit_technical_markers=extract_explicit_technical_markers(query),
        matched_explicit_markers=sorted(
            set(extract_explicit_technical_markers(query))
            & set(normalize_anchor_terms(raw_terms))
        ),
    )


def decide_multi_intent_sufficiency(
    intent_candidate_sets: Sequence[Iterable[dict[str, Any]]],
    *, expected_language: str, expected_release_id: str,
    term_document_frequency: Mapping[str, int], corpus_size: int,
) -> MultiIntentDecision:
    """Require independent candidate evidence for every already-decomposed intent.

    This function does not decompose user questions. The caller must supply each
    clause's separately retrieved candidate list; partial coverage abstains.
    """
    if not intent_candidate_sets:
        raise ValueError("intent_candidate_sets must contain at least one intent")
    decisions = []
    for i, candidates in enumerate(intent_candidate_sets, start=1):
        decision = decide_evidence_sufficiency(
            f"intent-{i}", candidates, expected_language=expected_language,
            expected_release_id=expected_release_id,
            term_document_frequency=term_document_frequency, corpus_size=corpus_size,
        )
        decisions.append(decision.to_dict())
    supported = sum(d["decision"] == DECISION_FOUND for d in decisions)
    all_covered = supported == len(decisions)
    return MultiIntentDecision(
        decision=DECISION_FOUND if all_covered else DECISION_PARTIAL,
        reason="all_intents_have_independent_verified_candidates" if all_covered else "partial_intent_coverage_abstain",
        total_intents=len(decisions), supported_intents=supported,
        intent_decisions=decisions,
    )
