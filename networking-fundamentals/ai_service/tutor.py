"""Local, offline knowledge base and grounded retrieval for the AI tutor.

This module intentionally has no third-party dependencies. It loads the
validated snapshot exported from the published v004 approved AI sections and
answers questions by retrieving and quoting matching approved lesson prose
with original source-section citations.

It is a deterministic extractive fallback, not a generative language model.
It never invents text or citations: when no approved section matches with
enough confidence it returns an honest "not found in course content" reply.
"""

from __future__ import annotations

import math
import re
import unicodedata
from dataclasses import dataclass
from pathlib import Path
from typing import Any, Iterable, Literal

from snapshot import (
    MODEL_NAME,
    REQUIRED_CONTENT_VERSION,
    SnapshotValidationError,
    load_snapshot_document,
)

Language = Literal["en", "ar"]
Mode = Literal["general", "course"]

_DIACRITICS = re.compile(r"[\u0617-\u061A\u064B-\u0652\u0670\u06D6-\u06ED]")
_NON_WORD = re.compile(r"[^\w]+", re.UNICODE)

_EN_STOPWORDS = frozenset(
    """a an and are as at be been being by can could did do does doing done for
    from had has have having how i if in into is it its me more most my no not
    of on only or our over should so some such than that the their them then
    there these they this those through to under very was we were what when
    where which who whom whose why will with would you your about after
    before between during if while also any all each every other another both
    few many much own same too just such can may might must shall need needs
    explain describe compare tell give please show mean means meaning work
    works working use used uses using difference different key main point
    points quickly exactly simple simply brief briefly learn learns learning
    rule rules has have had us happen happens happened recognize recognise
    identify support supports supported arabic english""".split()
)
_AR_STOPWORDS = frozenset(
    """و في من على إلى إلا عن ما هل ماذا لماذا كيف متى أين هذا هذه ذلك تلك
    التي الذي الذين هو هي هم هن أنا أنت نحن ان أو ثم قد كان كانت يكون تكون
    يا مع اشرح وضح صف قارن بين لي اذكر عرف حلل كم أي باختصار باختصار
    باستخدام من فضلك بين حول خلال عند عندما إذا وأيضا أيضا فقط جدا لا
    توجد يوجد يعمل تعمل تفعل يحدث يدعم تدعم تعرف تتعرف تستكشف
    نقاط نقطة رئيسية أساسيات
    بالعربية العربية بالإنجليزية الإنجليزية عربي إنجليزي""".split()
)
_STOPWORDS = _EN_STOPWORDS | _AR_STOPWORDS
_ARABIC_CHAR = re.compile(r"[\u0600-\u06FF]")
_AR_PREFIXES = ("وال", "بال", "فال", "كال", "لل", "ال")
_AR_SINGLE_PREFIXES = ("و", "ف")
_AR_CLITIC_REST = frozenset(
    ("ما", "ماذا", "هل", "لماذا", "كيف", "اين", "متي", "كم", "اي")
)
_AR_SUFFIXES = ("ها", "هم", "هن", "كم", "كن", "نا")


def normalize_token(token: str) -> str:
    """Normalizes an Arabic or English token for lexical matching.

    Arabic tokens get light normalization: diacritics/tatweel removal,
    alef/ya/ta-marbuta unification, common attached conjunction/preposition
    prefixes (``ال``, ``وال``, ``بال``, ``و``, ``ف``...), and attached pronoun
    suffixes when the stem stays at least four characters long. No root
    extraction is attempted.
    """
    value = _DIACRITICS.sub("", token)
    value = value.replace("\u0640", "")
    value = value.replace("أ", "ا").replace("إ", "ا").replace("آ", "ا")
    value = value.replace("ى", "ي").replace("ة", "ه").replace("ؤ", "و")
    value = value.replace("ئ", "ي")
    if _ARABIC_CHAR.search(value):
        for prefix in _AR_PREFIXES:
            if value.startswith(prefix) and len(value) - len(prefix) >= 3:
                value = value[len(prefix):]
                break
        else:
            for prefix in _AR_SINGLE_PREFIXES:
                if not value.startswith(prefix):
                    continue
                rest = value[len(prefix):]
                if len(rest) >= 3 or rest in _AR_CLITIC_REST:
                    value = rest
                break
        for suffix in _AR_SUFFIXES:
            if value.endswith(suffix) and len(value) - len(suffix) >= 4:
                value = value[: -len(suffix)]
                break
    return value.casefold()


_NORMALIZED_STOPWORDS = frozenset(
    normalize_token(word) for word in _STOPWORDS
)


def tokenize(text: str) -> list[str]:
    """Splits text into normalized, stopword-filtered tokens.

    English tokens get a light plural ``-s`` strip (``vlans`` -> ``vlan``) so
    singular/plural wording matches; no other stemming is attempted.
    """
    normalized = unicodedata.normalize("NFKC", text)
    tokens: list[str] = []
    for raw in _NON_WORD.split(normalized):
        token = normalize_token(raw)
        if len(token) < 2 or token in _NORMALIZED_STOPWORDS:
            continue
        if token.isascii() and len(token) >= 7 and token.endswith("ing"):
            token = token[:-3]
            if token in _NORMALIZED_STOPWORDS:
                continue
        if (
            token.isascii()
            and len(token) >= 4
            and token.endswith("s")
            and not token.endswith(("ss", "us", "is"))
        ):
            if len(token) >= 5 and token.endswith("ies"):
                token = token[:-3] + "y"
            elif len(token) >= 5 and token.endswith(
                ("sses", "xes", "zes", "ches", "shes")
            ):
                token = token[:-2]
            else:
                token = token[:-1]
            if token in _NORMALIZED_STOPWORDS:
                continue
        tokens.append(token)
    return tokens


@dataclass(frozen=True)
class Citation:
    source_id: str
    course_id: str
    lesson_id: str
    section_id: str
    lesson_title: str
    course_title: str

    def as_dict(self) -> dict[str, str]:
        return {
            "sourceId": self.source_id,
            "courseId": self.course_id,
            "lessonId": self.lesson_id,
            "sectionId": self.section_id,
            "lessonTitle": self.lesson_title,
            "courseTitle": self.course_title,
        }


@dataclass(frozen=True)
class SourceSection:
    """One approved bilingual lesson from the v004 snapshot."""

    ai_section_ids_en: str
    ai_section_ids_ar: str
    course_id: str
    lesson_id: str
    order: int
    title_en: str
    title_ar: str
    course_title_en: str
    course_title_ar: str
    text_en: str
    text_ar: str
    source_refs_en: tuple[str, ...]
    source_refs_ar: tuple[str, ...]
    checksum_en: str
    checksum_ar: str

    def title(self, language: Language) -> str:
        return self.title_ar if language == "ar" else self.title_en

    def course_title(self, language: Language) -> str:
        return self.course_title_ar if language == "ar" else self.course_title_en

    def text(self, language: Language) -> str:
        return self.text_ar if language == "ar" else self.text_en

    def source_refs(self, language: Language) -> tuple[str, ...]:
        return self.source_refs_ar if language == "ar" else self.source_refs_en

    @property
    def source_ids(self) -> tuple[str, ...]:
        merged = list(self.source_refs_en)
        merged.extend(
            ref for ref in self.source_refs_ar if ref not in self.source_refs_en
        )
        return tuple(merged)

    def citations(self, language: Language) -> tuple[Citation, ...]:
        citations: list[Citation] = []
        for ref in self.source_refs(language):
            lesson_id, _, section_id = ref.partition("#")
            citations.append(
                Citation(
                    source_id=ref,
                    course_id=self.course_id,
                    lesson_id=lesson_id,
                    section_id=section_id,
                    lesson_title=self.title(language),
                    course_title=self.course_title(language),
                )
            )
        return tuple(citations)


def load_sections(
    snapshot_path: Path,
    required_version: str = REQUIRED_CONTENT_VERSION,
):
    """Loads and validates the exported v004 snapshot.

    Only the validated snapshot is read; there is no fallback to the
    git-managed v003 content tree or to any other version. The snapshot
    validator enforces the version, checksums, required fields, and uniqueness
    before this function builds bilingual retrieval documents.
    """
    document = load_snapshot_document(Path(snapshot_path), required_version)

    grouped: dict[str, dict[str, dict[str, Any]]] = {}
    for item in document.sections:
        grouped.setdefault(item["lessonId"], {})[item["language"]] = item

    sections: list[SourceSection] = []
    for lesson_id, pair in sorted(grouped.items()):
        if set(pair) != {"en", "ar"}:
            raise SnapshotValidationError(
                f"lesson {lesson_id} must have both en and ar sections"
            )
        en = pair["en"]
        ar = pair["ar"]
        course_title = en["courseTitle"]
        lesson_title = en["lessonTitle"]
        sections.append(
            SourceSection(
                ai_section_ids_en=en["aiSectionId"],
                ai_section_ids_ar=ar["aiSectionId"],
                course_id=en["courseId"],
                lesson_id=lesson_id,
                order=min(en["order"], ar["order"]),
                title_en=lesson_title["en"].strip(),
                title_ar=lesson_title["ar"].strip(),
                course_title_en=course_title["en"].strip(),
                course_title_ar=course_title["ar"].strip(),
                text_en=en["body"].strip(),
                text_ar=ar["body"].strip(),
                source_refs_en=tuple(en["sourceSectionRefs"]),
                source_refs_ar=tuple(ar["sourceSectionRefs"]),
                checksum_en=en["checksum"],
                checksum_ar=ar["checksum"],
            )
        )
    sections.sort(key=lambda item: (item.order, item.lesson_id))
    return document, sections


@dataclass(frozen=True)
class Answer:
    text: str
    language: Language
    mode: Mode
    content_version: str
    grounded: bool
    citations: tuple[Citation, ...]
    model: str = MODEL_NAME


class KnowledgeBase:
    """In-memory BM25 index over approved bilingual content sections."""

    def __init__(
        self,
        version: str,
        sections: list[SourceSection],
        *,
        snapshot_checksum: str = "",
    ) -> None:
        self.version = version
        self.sections = sections
        self.snapshot_checksum = snapshot_checksum
        self.model = MODEL_NAME
        self._docs: dict[Language, list[list[str]]] = {"en": [], "ar": []}
        self._freqs: dict[Language, list[dict[str, int]]] = {"en": [], "ar": []}
        self._df: dict[Language, dict[str, int]] = {"en": {}, "ar": {}}
        for section in sections:
            # Both languages are indexed in both retrieval indexes so a
            # code-switched question (for example an Arabic term inside an
            # English question) can still find the matching approved section.
            # Only the requested language's text is returned and cited.
            bilingual = " ".join(
                (
                    section.title_en,
                    section.title_ar,
                    section.text_en,
                    section.text_ar,
                )
            )
            for language in ("en", "ar"):
                tokens = tokenize(bilingual)
                self._docs[language].append(tokens)
                freq: dict[str, int] = {}
                for token in tokens:
                    freq[token] = freq.get(token, 0) + 1
                self._freqs[language].append(freq)
                for token in freq:
                    self._df[language][token] = (
                        self._df[language].get(token, 0) + 1
                    )

    @property
    def section_count(self) -> int:
        """Number of bilingual lesson documents in the index."""
        return len(self.sections)

    @property
    def snapshot_section_count(self) -> int:
        """Number of approved per-language sections in the snapshot."""
        return sum(
            (1 if section.ai_section_ids_en else 0)
            + (1 if section.ai_section_ids_ar else 0)
            for section in self.sections
        )

    @property
    def all_source_ids(self) -> set[str]:
        return {ref for section in self.sections for ref in section.source_ids}

    def _bm25(
        self,
        language: Language,
        query_tokens: list[str],
        candidate_indices: Iterable[int],
    ) -> list[tuple[float, int, int]]:
        indices = list(candidate_indices)
        if not indices:
            return []
        total_docs = len(self._docs[language])
        if total_docs == 0:
            return []
        lengths = [len(self._docs[language][i]) for i in indices]
        avg_len = sum(lengths) / len(lengths) or 1.0
        k1 = 1.5
        b = 0.75
        unique_query = list(dict.fromkeys(query_tokens))
        results: list[tuple[float, int, int]] = []
        for index in indices:
            freq = self._freqs[language][index]
            doc_len = len(self._docs[language][index])
            score = 0.0
            matched = 0
            for token in unique_query:
                tf = freq.get(token, 0)
                if tf == 0:
                    continue
                matched += 1
                df = self._df[language].get(token, 0)
                idf = math.log(1 + (total_docs - df + 0.5) / (df + 0.5))
                denom = tf + k1 * (1 - b + b * doc_len / avg_len)
                score += idf * (tf * (k1 + 1)) / denom
            if score > 0:
                results.append((score, matched, index))
        results.sort(key=lambda item: (-item[0], item[2]))
        return results

    def answer(
        self,
        question: str,
        language: Language,
        mode: Mode,
        course_id: str | None = None,
        lesson_id: str | None = None,
    ) -> Answer:
        query_tokens = tokenize(question)
        max_citations = 3
        if not query_tokens:
            return self._ungrounded(language, mode, "empty")

        # If the question names an uppercase acronym (for example BGP or SQL)
        # that appears nowhere in the approved content, refuse instead of
        # grounding on the surrounding generic words such as "routing".
        vocabulary = self._df[language]
        for raw in re.findall(r"[A-Za-z0-9]+", question):
            if re.fullmatch(r"[A-Z][A-Z0-9]{1,5}s?", raw):
                acronym_tokens = tokenize(raw)
                if acronym_tokens and all(
                    token not in vocabulary for token in acronym_tokens
                ):
                    return self._ungrounded(language, mode, "unknown_acronym")

        candidates = [
            index
            for index, section in enumerate(self.sections)
            if (course_id is None or section.course_id == course_id)
            and (lesson_id is None or section.lesson_id == lesson_id)
            and section.text(language)
        ]
        ranked = self._bm25(language, query_tokens, candidates)
        if not ranked:
            return self._ungrounded(language, mode, "no_match")

        unique_query = list(dict.fromkeys(query_tokens))
        top_score = ranked[0][0]
        # Require at least 60% of the unique query tokens to match the top
        # section, rounded up (for a two-term question both must match). When
        # part of the question is outside the approved vocabulary, require at
        # least three corroborating matches so an off-topic question cannot be
        # grounded on a couple of generic words.
        required_matches = max(1, (len(unique_query) * 3 + 4) // 5)
        oov_tokens = [token for token in unique_query if token not in vocabulary]
        if oov_tokens and len(unique_query) >= 3:
            required_matches = max(required_matches, 3)
        selected: list[tuple[float, int, int]] = []
        for score, matched, index in ranked:
            if score < top_score * 0.35 or matched < required_matches:
                break
            selected.append((score, matched, index))
            if len(selected) >= max_citations:
                break

        # Determine which query tokens the current selection actually covers.
        query_token_set = set(unique_query)
        covered_tokens: set[str] = set()
        for _, _, index in selected:
            covered_tokens.update(
                set(self._freqs[language][index].keys()) & query_token_set
            )
        if not selected and query_token_set - covered_tokens:
            # No single section passed the strict threshold. Try to assemble
            # a cross-section answer from the best-ranked sections that
            # together cover all query tokens.
            if oov_tokens:
                return self._ungrounded(language, mode, "no_match")
            coverage_selected: list[tuple[float, int, int]] = []
            covered_tokens = set()
            for score, matched, index in ranked:
                section_tokens = (
                    set(self._freqs[language][index].keys()) & query_token_set
                )
                new_tokens = section_tokens - covered_tokens
                if not new_tokens:
                    continue
                coverage_selected.append((score, matched, index))
                covered_tokens.update(section_tokens)
                if covered_tokens >= query_token_set:
                    break
                if len(coverage_selected) >= max_citations:
                    break
            if not coverage_selected or covered_tokens != query_token_set:
                return self._ungrounded(language, mode, "no_match")
            selected = coverage_selected

        if not selected:
            return self._ungrounded(language, mode, "no_match")

        parts: list[str] = []
        citations: list[Citation] = []
        seen_citations: set[str] = set()
        for _, _, index in selected:
            section = self.sections[index]
            text = section.text(language).strip()
            if not text or text in parts:
                continue
            parts.append(text)
            for citation in section.citations(language):
                if citation.source_id not in seen_citations:
                    seen_citations.add(citation.source_id)
                    citations.append(citation)

        if language == "ar":
            lead = "استنادًا إلى محتوى الدورة المعتمد:"
        else:
            lead = "Based on the approved course content:"
        answer_text = f"{lead}\n\n" + "\n\n".join(parts)
        return Answer(
            text=answer_text,
            language=language,
            mode=mode,
            content_version=self.version,
            grounded=True,
            citations=tuple(citations),
        )

    def _ungrounded(self, language: Language, mode: Mode, reason: str) -> Answer:
        if language == "ar":
            if mode == "course":
                text = (
                    "لم أجد إجابة موثوقة لهذا السؤال في محتوى "
                    "الدورة المعتمد. جرّب إعادة صياغته أو استخدام "
                    "كلمات مفتاحية من الدرس."
                )
            else:
                text = (
                    "لا يوجد في محتوى الدورة المعتمد ما يكفي للإجابة "
                    "عن هذا السؤال. يمكنني مساعدتك في موضوعات "
                    "أساسيات الشبكات المشمولة في الدروس."
                )
        else:
            if mode == "course":
                text = (
                    "I could not find a reliable answer to this question "
                    "in the approved course content. Try rephrasing it or "
                    "using key terms from the lesson."
                )
            else:
                text = (
                    "The approved course content does not cover this "
                    "question well enough to answer it reliably. I can "
                    "help with the networking fundamentals topics in the "
                    "lessons."
                )
        return Answer(
            text=text,
            language=language,
            mode=mode,
            content_version=self.version,
            grounded=False,
            citations=(),
        )
