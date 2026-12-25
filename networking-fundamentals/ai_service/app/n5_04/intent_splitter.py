from __future__ import annotations

import re


MAX_INTENTS = 5

_SPLIT_CUE = re.compile(
    r"(?<!\w)(?:"
    r"(?:وضح|اشرح|اذكر|بيّن|بين)"
    r"\s+(?:أيضًا|ايضا|كمان|كذلك)"
    r"|بالإضافة\s+إلى\s+ذلك"
    r"|also\s+(?:explain|describe|clarify|tell\s+me|show)"
    r"|in\s+addition(?:\s+to\s+that)?"
    r")(?!\w)",
    flags=re.IGNORECASE,
)

_TRIM_CHARS = " \t\r\n,،;；:—-"


class IntentSplitError(ValueError):
    """Raised when question decomposition is ambiguous or excessive."""


def split_question_into_intents(question: str) -> list[str]:
    """
    Split a question only at explicit additional-task markers.

    Ordinary conjunctions such as 'and' and 'و' do not trigger splitting.
    """

    if not isinstance(question, str) or not question.strip():
        raise ValueError("question must be a non-empty string")

    original = question.strip()
    matches = list(_SPLIT_CUE.finditer(original))

    if not matches:
        return [original]

    intents: list[str] = []
    start = 0

    for match in matches:
        clause = original[start:match.start()].strip(_TRIM_CHARS)

        if not clause:
            raise IntentSplitError(
                "explicit_intent_marker_has_no_preceding_clause"
            )

        intents.append(clause)
        start = match.end()

    final_clause = original[start:].strip(_TRIM_CHARS)

    if not final_clause:
        raise IntentSplitError(
            "explicit_intent_marker_has_no_following_clause"
        )

    intents.append(final_clause)

    if len(intents) > MAX_INTENTS:
        raise IntentSplitError("too_many_intents")

    if any(len(intent) < 3 for intent in intents):
        raise IntentSplitError("intent_clause_too_short")

    return intents