"""Strict, fail-closed snapshot loader for the exported approved AI content.

The backend exporter writes server-only AI sections for the published content
version. A local snapshot generated from those documents is the only source
the AI tutor service is allowed to read. This module validates the snapshot
before any section reaches retrieval:

- content version must match the required version (``v004`` by default);
- the top-level shape and every section's field set must be exact;
- every section checksum and the snapshot checksum must match the canonical
  JSON SHA-256 digest;
- duplicate IDs, duplicate lesson/language pairs, missing fields, empty
  bodies, unknown languages, invalid source references, and assessment-answer
  patterns are rejected.

There is no fallback to the git-managed ``v003`` content tree or to any other
version. A missing or invalid snapshot is reported as not ready.
"""

from __future__ import annotations

import hashlib
import json
import re
from dataclasses import dataclass
from pathlib import Path
from typing import Any

SNAPSHOT_FORMAT_VERSION = 1
REQUIRED_CONTENT_VERSION = "v004"
MODEL_NAME = "grounded-retrieval-v1"

STATE_VERIFIED = "verified"
STATE_MISSING = "missing"
STATE_INVALID = "invalid"
STATE_VERSION_MISMATCH = "version_mismatch"

VERSION_RE = re.compile(r"^v\d{3}$")
AI_SECTION_ID_RE = re.compile(r"^ai-c\d{2}-(?:l\d{2}|course)-\d{3}$")
COURSE_ID_RE = re.compile(r"^course-\d{2}$")
LESSON_ID_RE = re.compile(r"^lesson-\d{2}-\d{2}$")
HEX64_RE = re.compile(r"^[0-9a-f]{64}$")

TOP_LEVEL_KEYS = frozenset(
    {
        "snapshotFormatVersion",
        "contentVersion",
        "model",
        "sectionCount",
        "sections",
        "snapshotChecksum",
    }
)
TOP_LEVEL_CHECKSUM_KEYS = (
    "snapshotFormatVersion",
    "contentVersion",
    "model",
    "sectionCount",
    "sections",
)
SECTION_KEYS = frozenset(
    {
        "aiSectionId",
        "contentVersion",
        "courseId",
        "courseTitle",
        "lessonId",
        "lessonTitle",
        "language",
        "body",
        "sourceRef",
        "sourceSectionRefs",
        "order",
        "approved",
        "sourceChecksum",
        "checksum",
    }
)
LANGUAGES = ("en", "ar")

# Same protected-assessment patterns enforced by the backend exporter. A
# snapshot carrying quiz IDs, answer keys, or explanations is rejected.
FORBIDDEN_VALUE_PATTERNS = (
    re.compile(r"quiz-c0[1-6]-(?:l\d{2}|final)", re.IGNORECASE),
    re.compile(r"\bcorrectOption(?:Ids?)?\b", re.IGNORECASE),
    re.compile(r"\bcorrect\s+answers?\b", re.IGNORECASE),
    re.compile(r"\bcorrectAnswers?\b", re.IGNORECASE),
    re.compile(r"\bexplanation\b", re.IGNORECASE),
)


class SnapshotValidationError(ValueError):
    """Raised when the snapshot cannot be trusted."""

    def __init__(
        self,
        message: str,
        *,
        validation_status: str = STATE_INVALID,
        content_version: str | None = None,
        snapshot_checksum: str | None = None,
    ) -> None:
        super().__init__(message)
        self.validation_status = validation_status
        self.content_version = content_version
        self.snapshot_checksum = snapshot_checksum


@dataclass(frozen=True)
class SnapshotDocument:
    """A fully validated v004 snapshot."""

    content_version: str
    model: str
    section_count: int
    snapshot_checksum: str
    sections: tuple[dict[str, Any], ...]
    validation_status: str = STATE_VERIFIED


def canonical_json(value: Any) -> str:
    """Serializes JSON deterministically (sorted keys, no whitespace)."""
    return json.dumps(
        value,
        sort_keys=True,
        separators=(",", ":"),
        ensure_ascii=False,
    )


def sha256_text(text: str) -> str:
    return hashlib.sha256(text.encode("utf-8")).hexdigest()


def compute_section_checksum(section: dict[str, Any]) -> str:
    """Hash of a snapshot section without its own ``checksum`` field."""
    payload = {key: value for key, value in section.items() if key != "checksum"}
    return sha256_text(canonical_json(payload))


def compute_snapshot_checksum(document: dict[str, Any]) -> str:
    """Hash over the canonical snapshot fields without ``snapshotChecksum``."""
    payload = {key: document[key] for key in TOP_LEVEL_CHECKSUM_KEYS}
    return sha256_text(canonical_json(payload))


def _is_int(value: Any) -> bool:
    return isinstance(value, int) and not isinstance(value, bool)


def _check_bilingual(
    value: Any,
    where: str,
    *,
    error_context: dict[str, Any],
) -> dict[str, str]:
    if not isinstance(value, dict):
        raise SnapshotValidationError(
            f"{where} must be a bilingual object", **error_context
        )
    if set(value) != set(LANGUAGES):
        raise SnapshotValidationError(
            f"{where} must contain exactly en and ar", **error_context
        )
    out: dict[str, str] = {}
    for language in LANGUAGES:
        text = value.get(language)
        if not isinstance(text, str) or not text.strip():
            raise SnapshotValidationError(
                f"{where}.{language} must be a non-empty string",
                **error_context,
            )
        out[language] = text
    return out


def _check_no_forbidden_values(
    section: dict[str, Any],
    where: str,
    *,
    error_context: dict[str, Any],
) -> None:
    for key, value in section.items():
        if key == "checksum":
            continue
        texts: list[str] = []
        if isinstance(value, str):
            texts.append(value)
        elif isinstance(value, dict):
            texts.extend(str(item) for item in value.values())
        elif isinstance(value, list):
            texts.extend(str(item) for item in value)
        for text in texts:
            for pattern in FORBIDDEN_VALUE_PATTERNS:
                if pattern.search(text):
                    raise SnapshotValidationError(
                        f"{where}.{key} contains a forbidden assessment token",
                        **error_context,
                    )


def validate_snapshot_document(
    document: Any,
    required_version: str = REQUIRED_CONTENT_VERSION,
) -> SnapshotDocument:
    """Validates one parsed snapshot document and returns typed metadata."""
    if not isinstance(required_version, str) or not VERSION_RE.fullmatch(
        required_version
    ):
        raise SnapshotValidationError(
            "AI_REQUIRED_CONTENT_VERSION must match ^v\\d{3}$",
        )
    if not isinstance(document, dict):
        raise SnapshotValidationError("snapshot root must be a JSON object")

    loaded_version = (
        document.get("contentVersion")
        if isinstance(document.get("contentVersion"), str)
        else None
    )
    loaded_checksum = (
        document.get("snapshotChecksum")
        if isinstance(document.get("snapshotChecksum"), str)
        else None
    )
    context: dict[str, Any] = {
        "content_version": loaded_version,
        "snapshot_checksum": loaded_checksum,
    }

    if loaded_version is None or not VERSION_RE.fullmatch(loaded_version):
        raise SnapshotValidationError(
            "snapshot contentVersion is missing or invalid", **context
        )
    if loaded_version != required_version:
        raise SnapshotValidationError(
            f"snapshot contentVersion {loaded_version} does not match "
            f"required {required_version}",
            validation_status=STATE_VERSION_MISMATCH,
            **context,
        )

    keys = set(document)
    if keys != TOP_LEVEL_KEYS:
        missing = sorted(TOP_LEVEL_KEYS - keys)
        extra = sorted(keys - TOP_LEVEL_KEYS)
        raise SnapshotValidationError(
            f"snapshot top-level fields mismatch (missing={missing}, "
            f"extra={extra})",
            **context,
        )

    if document["snapshotFormatVersion"] != SNAPSHOT_FORMAT_VERSION:
        raise SnapshotValidationError(
            "snapshotFormatVersion must be 1", **context
        )
    if document["model"] != MODEL_NAME:
        raise SnapshotValidationError(
            f"snapshot model must be {MODEL_NAME}", **context
        )
    section_count = document["sectionCount"]
    if not _is_int(section_count) or section_count < 1:
        raise SnapshotValidationError(
            "sectionCount must be a positive integer", **context
        )
    sections = document["sections"]
    if not isinstance(sections, list) or not sections:
        raise SnapshotValidationError(
            "sections must be a non-empty list", **context
        )
    if len(sections) != section_count:
        raise SnapshotValidationError(
            f"sectionCount {section_count} does not match "
            f"{len(sections)} sections",
            **context,
        )

    checksum = document["snapshotChecksum"]
    if not isinstance(checksum, str) or not HEX64_RE.fullmatch(checksum):
        raise SnapshotValidationError(
            "snapshotChecksum must be a 64-char lowercase SHA-256 hex digest",
            **context,
        )
    expected_checksum = compute_snapshot_checksum(document)
    if checksum != expected_checksum:
        raise SnapshotValidationError(
            "snapshotChecksum does not match the canonical snapshot content",
            **context,
        )

    seen_ids: set[str] = set()
    seen_lessons_languages: set[tuple[str, str]] = set()
    course_titles: dict[str, dict[str, str]] = {}
    lesson_titles: dict[str, dict[str, str]] = {}
    lesson_courses: dict[str, str] = {}
    lesson_languages: dict[str, set[str]] = {}

    for index, section in enumerate(sections):
        where = f"sections[{index}]"
        if not isinstance(section, dict):
            raise SnapshotValidationError(
                f"{where} must be an object", **context
            )
        section_keys = set(section)
        if section_keys != SECTION_KEYS:
            missing = sorted(SECTION_KEYS - section_keys)
            extra = sorted(section_keys - SECTION_KEYS)
            raise SnapshotValidationError(
                f"{where} fields mismatch (missing={missing}, extra={extra})",
                **context,
            )
        _check_no_forbidden_values(section, where, error_context=context)

        ai_section_id = section["aiSectionId"]
        if (
            not isinstance(ai_section_id, str)
            or not AI_SECTION_ID_RE.fullmatch(ai_section_id)
        ):
            raise SnapshotValidationError(
                f"{where}.aiSectionId is invalid", **context
            )
        if ai_section_id in seen_ids:
            raise SnapshotValidationError(
                f"duplicate aiSectionId {ai_section_id}", **context
            )
        seen_ids.add(ai_section_id)

        if section["contentVersion"] != loaded_version:
            raise SnapshotValidationError(
                f"{where}.contentVersion must equal {loaded_version}",
                **context,
            )

        course_id = section["courseId"]
        lesson_id = section["lessonId"]
        if (
            not isinstance(course_id, str)
            or not COURSE_ID_RE.fullmatch(course_id)
        ):
            raise SnapshotValidationError(
                f"{where}.courseId is invalid", **context
            )
        if (
            not isinstance(lesson_id, str)
            or not LESSON_ID_RE.fullmatch(lesson_id)
        ):
            raise SnapshotValidationError(
                f"{where}.lessonId is invalid", **context
            )
        if lesson_id.split("-")[1] != course_id.split("-")[1]:
            raise SnapshotValidationError(
                f"{where} lesson {lesson_id} does not belong to {course_id}",
                **context,
            )

        course_title = _check_bilingual(
            section["courseTitle"],
            f"{where}.courseTitle",
            error_context=context,
        )
        lesson_title = _check_bilingual(
            section["lessonTitle"],
            f"{where}.lessonTitle",
            error_context=context,
        )
        previous_course_title = course_titles.setdefault(
            course_id, course_title
        )
        if previous_course_title != course_title:
            raise SnapshotValidationError(
                f"inconsistent courseTitle for {course_id}", **context
            )
        previous_lesson_title = lesson_titles.setdefault(
            lesson_id, lesson_title
        )
        if previous_lesson_title != lesson_title:
            raise SnapshotValidationError(
                f"inconsistent lessonTitle for {lesson_id}", **context
            )
        previous_course = lesson_courses.setdefault(lesson_id, course_id)
        if previous_course != course_id:
            raise SnapshotValidationError(
                f"lesson {lesson_id} is attached to multiple courses",
                **context,
            )

        language = section["language"]
        if language not in LANGUAGES:
            raise SnapshotValidationError(
                f"{where}.language must be en or ar", **context
            )
        if (lesson_id, language) in seen_lessons_languages:
            raise SnapshotValidationError(
                f"duplicate section for {lesson_id}/{language}", **context
            )
        seen_lessons_languages.add((lesson_id, language))
        lesson_languages.setdefault(lesson_id, set()).add(language)

        expected_suffix = "-001" if language == "en" else "-002"
        if not ai_section_id.endswith(expected_suffix):
            raise SnapshotValidationError(
                f"{where}.aiSectionId suffix does not match language",
                **context,
            )

        body = section["body"]
        if not isinstance(body, str) or not body.strip():
            raise SnapshotValidationError(
                f"{where}.body must be a non-empty string", **context
            )

        source_ref = section["sourceRef"]
        if source_ref != f"{lesson_id}#sections":
            raise SnapshotValidationError(
                f"{where}.sourceRef must be {lesson_id}#sections", **context
            )

        refs = section["sourceSectionRefs"]
        if not isinstance(refs, list) or not refs:
            raise SnapshotValidationError(
                f"{where}.sourceSectionRefs must be a non-empty list",
                **context,
            )
        seen_refs: set[str] = set()
        ref_pattern = re.compile(rf"^{re.escape(lesson_id)}#sec-\d{{2}}$")
        for ref in refs:
            if not isinstance(ref, str) or not ref_pattern.fullmatch(ref):
                raise SnapshotValidationError(
                    f"{where}.sourceSectionRefs contains invalid ref",
                    **context,
                )
            if ref in seen_refs:
                raise SnapshotValidationError(
                    f"{where}.sourceSectionRefs contains duplicate {ref}",
                    **context,
                )
            seen_refs.add(ref)

        order = section["order"]
        if not _is_int(order) or order < 1:
            raise SnapshotValidationError(
                f"{where}.order must be a positive integer", **context
            )
        if section["approved"] is not True:
            raise SnapshotValidationError(
                f"{where}.approved must be true", **context
            )

        source_checksum = section["sourceChecksum"]
        if not isinstance(source_checksum, str) or not HEX64_RE.fullmatch(
            source_checksum
        ):
            raise SnapshotValidationError(
                f"{where}.sourceChecksum must be a SHA-256 hex digest",
                **context,
            )

        section_checksum = section["checksum"]
        if not isinstance(section_checksum, str) or not HEX64_RE.fullmatch(
            section_checksum
        ):
            raise SnapshotValidationError(
                f"{where}.checksum must be a SHA-256 hex digest", **context
            )
        if section_checksum != compute_section_checksum(section):
            raise SnapshotValidationError(
                f"{where}.checksum does not match the section content",
                **context,
            )

    for lesson_id, languages in lesson_languages.items():
        if languages != set(LANGUAGES):
            raise SnapshotValidationError(
                f"lesson {lesson_id} must have both en and ar sections",
                **context,
            )

    return SnapshotDocument(
        content_version=loaded_version,
        model=MODEL_NAME,
        section_count=section_count,
        snapshot_checksum=checksum,
        sections=tuple(dict(section) for section in sections),
        validation_status=STATE_VERIFIED,
    )


def load_snapshot_document(
    path: Path,
    required_version: str = REQUIRED_CONTENT_VERSION,
) -> SnapshotDocument:
    """Reads and validates a snapshot file. Any error fails closed."""
    try:
        raw = path.read_text("utf-8")
    except FileNotFoundError as error:
        raise SnapshotValidationError(
            f"snapshot file not found: {path}",
            validation_status=STATE_MISSING,
        ) from error
    except OSError as error:
        raise SnapshotValidationError(
            f"snapshot file is unreadable: {path} ({type(error).__name__})",
            validation_status=STATE_MISSING,
        ) from error

    try:
        document = json.loads(raw)
    except json.JSONDecodeError as error:
        raise SnapshotValidationError(
            f"snapshot is not valid JSON: {error.msg}",
        ) from error

    return validate_snapshot_document(document, required_version)
