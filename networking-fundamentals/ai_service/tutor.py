"""Local, offline knowledge base and grounded retrieval for the AI tutor.

This module intentionally has no third-party dependencies. It loads the
git-managed, approved bilingual course content (the same public content the
N3-05 exporter reads) and answers questions by retrieving and quoting matching
source sections with reference IDs.

It is a deterministic extractive fallback, not a generative language model.
It never invents text or citations: when no approved section matches with
enough confidence it returns an honest "not found in course content" reply.
"""

from __future__ import annotations

import json
import math
import re
import unicodedata
from dataclasses import dataclass
from pathlib import Path
from typing import Any, Iterable, Literal

Language = Literal["en", "ar"]
Mode = Literal["general", "course"]

_DIACRITICS = re.compile(r"[\u0617-\u061A\u064B-\u0652\u0670\u06D6-\u06ED]")
_NON_WORD = re.compile(r"[^\w]+", re.UNICODE)

_EN_STOPWORDS = frozenset(
    """a an and are as at be by can do does for from how i in is it of on or
    that the this to was what when where which who why will with you your
    explain describe compare tell give please show mean means meaning work
    works working use used uses using difference different key main point
    points quickly exactly simple simply brief briefly learn learns learning
    rule rules has have had us""".split()
)
_AR_STOPWORDS = frozenset(
    """و في من على إلى الا عن ما هل ماذا كيف لماذا متى اين هذا هذه ذلك
    التي الذي الذين هو هي هم ان او ثم قد كان يكون كانت يكونون يا مع
    اشرح وضح صف قارن بين لي اذكر عرف حلل كم اي باختصار باختصار
    باستخدام من فضلك""".split()
)
_STOPWORDS = _EN_STOPWORDS | _AR_STOPWORDS
_ARABIC_CHAR = re.compile(r"[\u0600-\u06FF]")
_AR_PREFIXES = ("وال", "بال", "فال", "كال", "لل", "ال")


def normalize_token(token: str) -> str:
    """Normalizes an Arabic or English token for lexical matching.

    Arabic tokens get light prefix stripping for the definite article and
    common attached conjunctions/prepositions (``ال``, ``وال``, ``بال``,
    ``لل``...). No stemming or root extraction is attempted.
    """
    value = _DIACRITICS.sub("", token)
    value = value.replace("أ", "ا").replace("إ", "ا").replace("آ", "ا")
    value = value.replace("ى", "ي").replace("ة", "ه").replace("ؤ", "و")
    value = value.replace("ئ", "ي")
    if _ARABIC_CHAR.search(value):
        for prefix in _AR_PREFIXES:
            if value.startswith(prefix) and len(value) - len(prefix) >= 3:
                value = value[len(prefix):]
                break
    return value.casefold()


def tokenize(text: str) -> list[str]:
    """Splits text into normalized, stopword-filtered tokens.

    English tokens get a light plural ``-s`` strip (``vlans`` -> ``vlan``) so
    singular/plural wording matches; no other stemming is attempted.
    """
    normalized = unicodedata.normalize("NFKC", text)
    tokens: list[str] = []
    for raw in _NON_WORD.split(normalized):
        token = normalize_token(raw)
        if len(token) < 2 or token in _STOPWORDS:
            continue
        if (
            token.isascii()
            and len(token) >= 4
            and token.endswith("s")
            and not token.endswith(("ss", "us", "is"))
        ):
            token = token[:-1]
            if token in _STOPWORDS:
                continue
        tokens.append(token)
    return tokens


@dataclass(frozen=True)
class SourceSection:
    """One approved, citable bilingual section."""

    source_id: str
    course_id: str
    lesson_id: str
    section_id: str
    order: int
    title_en: str
    title_ar: str
    course_title_en: str
    course_title_ar: str
    text_en: str
    text_ar: str

    def title(self, language: Language) -> str:
        return self.title_ar if language == "ar" else self.title_en

    def course_title(self, language: Language) -> str:
        return self.course_title_ar if language == "ar" else self.course_title_en

    def text(self, language: Language) -> str:
        return self.text_ar if language == "ar" else self.text_en

    def citation(self, language: Language) -> dict[str, str]:
        return {
            "sourceId": self.source_id,
            "courseId": self.course_id,
            "lessonId": self.lesson_id,
            "sectionId": self.section_id,
            "lessonTitle": self.title(language),
            "courseTitle": self.course_title(language),
        }


def _localized(value: Any, language: Language) -> str:
    if not isinstance(value, dict):
        return ""
    text = value.get(language)
    return text.strip() if isinstance(text, str) else ""


def load_sections(
    content_root: Path,
) -> tuple[str, list[SourceSection]]:
    """Loads approved public content from the git-managed content directory.

    Only learner-visible section text and titles are read. Quiz banks,
    checkpoints, options, and answer keys are not part of this source tree.
    """
    manifest = json.loads((content_root / "manifest.json").read_text("utf-8"))
    version = str(manifest.get("contentVersion", ""))
    if not version:
        raise ValueError("manifest.json is missing contentVersion")

    courses: dict[str, dict[str, Any]] = {}
    for relative in manifest.get("courses", []):
        data = json.loads((content_root / relative).read_text("utf-8"))
        if data.get("status") == "approved":
            courses[str(data["courseId"])] = data

    sections: list[SourceSection] = []
    for relative in manifest.get("lessons", []):
        lesson = json.loads((content_root / relative).read_text("utf-8"))
        if lesson.get("status") != "approved":
            continue
        lesson_id = str(lesson["lessonId"])
        course_id = str(lesson["courseId"])
        course = courses.get(course_id, {})
        for section in lesson.get("sections", []):
            # Only prose sections are citable knowledge. Images, checkpoints,
            # and any unknown future types are skipped.
            if section.get("type") not in ("text", "example"):
                continue
            text_en = _localized(section.get("text"), "en")
            text_ar = _localized(section.get("text"), "ar")
            if not text_en and not text_ar:
                continue
            sections.append(
                SourceSection(
                    source_id=f"{lesson_id}#{section['sectionId']}",
                    course_id=course_id,
                    lesson_id=lesson_id,
                    section_id=str(section["sectionId"]),
                    order=int(lesson.get("order", 0)),
                    title_en=_localized(lesson.get("title"), "en"),
                    title_ar=_localized(lesson.get("title"), "ar"),
                    course_title_en=_localized(course.get("title"), "en"),
                    course_title_ar=_localized(course.get("title"), "ar"),
                    text_en=text_en,
                    text_ar=text_ar,
                )
            )
    sections.sort(key=lambda item: (item.order, item.lesson_id, item.section_id))
    return version, sections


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
class Answer:
    text: str
    language: Language
    mode: Mode
    content_version: str
    grounded: bool
    citations: tuple[Citation, ...]
    model: str = "grounded-retrieval-v1"


class KnowledgeBase:
    """In-memory BM25 index over approved bilingual content sections."""

    def __init__(self, version: str, sections: list[SourceSection]) -> None:
        self.version = version
        self.sections = sections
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
        return len(self.sections)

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
        # Require at least a modest share of the query vocabulary and a score
        # that is not far below the best hit, so weak unrelated matches are
        # rejected instead of being presented as a grounded answer.
        required_matches = max(1, math.ceil(len(unique_query) * 0.5))
        selected: list[tuple[float, int, int]] = []
        for score, matched, index in ranked:
            if score < top_score * 0.35 or matched < required_matches:
                break
            selected.append((score, matched, index))
            if len(selected) >= max_citations:
                break

        if not selected:
            return self._ungrounded(language, mode, "no_match")

        parts: list[str] = []
        citations: list[Citation] = []
        for _, _, index in selected:
            section = self.sections[index]
            text = section.text(language).strip()
            if text in parts:
                continue
            parts.append(text)
            citations.append(
                Citation(
                    source_id=section.source_id,
                    course_id=section.course_id,
                    lesson_id=section.lesson_id,
                    section_id=section.section_id,
                    lesson_title=section.title(language),
                    course_title=section.course_title(language),
                )
            )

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
