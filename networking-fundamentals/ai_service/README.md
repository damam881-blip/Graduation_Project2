# Local AI Tutor Service (N5)

Offline, local-only FastAPI service that answers learner questions from the
approved bilingual course content in `../backend/content` (manifest content
version `v003`).

## What is implemented

- **N5-02 approved bilingual KB**: `tutor.py` loads only approved courses and
  `text`/`example` sections from git-managed content. Quiz banks, checkpoints,
  options, and answer keys are not read or indexed. Each citable section has a
  stable reference ID `<lessonId>#<sectionId>`.
- **Retrieval**: pure-Python BM25 over English and Arabic tokens with light
  Arabic prefix normalization, English plural normalization, and bilingual
  indexing so code-switched questions can still find the matching approved
  section. Only the requested language's text is returned.
- **Grounded answers**: `KnowledgeBase.answer` returns quoted approved section
  text with structured citations (`sourceId`, `courseId`, `lessonId`,
  `sectionId`, `lessonTitle`, `courseTitle`). When the question is outside the
  approved content, or names an uppercase acronym absent from the content
  (for example BGP or SQL), it returns `grounded: false`, no citations, and a
  localized "not covered" reply. It never invents text or citations.
- **N5-03 HTTP adapter**: `main.py` exposes `GET /health/live`,
  `GET /health/ready`, and `POST /v1/chat` with Pydantic request/response
  validation, `X-Internal-Token` caller authentication, `contentVersion`
  conflict handling (409), empty/malformed request rejection (422), and
  graceful `503` when the knowledge base is unavailable.
- **N5-04 grounding/citations**: satisfied by the extractive adapter above:
  answers are quoted from actual approved sections, unsupported questions are
  rejected, and citations are built from the cited source section rather than
  generated text. Localized course/general reply wording exists for both
  languages. There is no generative model prompt template because this adapter
  does not generate free-form text.
- **N5-07 evaluation corpus**: `eval/corpus.json` holds 200 bilingual cases
  (70 curated in-scope, 24 course/lesson scope, 12 mixed-language, 58
  out-of-scope, 24 adversarial, 12 weak/malformed). `evaluate.py` runs them
  against the loaded knowledge base, checks citation/grounding/scope/safety
  invariants, runs HTTP contract checks, and writes `eval/report.json`
  including a 20-answer stratified sample for the pending human audit.

## What is NOT implemented

- **N5-01 / N5-08**: no local open-weight generative model is benchmarked or
  bundled. The installed environment has no model weights/runtime, and no
  external or hosted inference is used. `model` is `grounded-retrieval-v1`, a
  deterministic extractive fallback. An open-weight adapter can be added behind
  the same `KnowledgeBase`/HTTP contract once weights and a CPU runtime exist.
- **Human audit**: `eval/report.json` marks the audit sample `pending`; the
  automated corpus is a regression baseline, not a completed human audit.
- **N5-08 laptop + Emulators + phone concurrency benchmark**: not measured in
  this environment.

## Commands

From `networking-fundamentals/ai_service`:

```powershell
python -m pytest tests -q
python evaluate.py
python eval/build_corpus.py   # only when regenerating eval/corpus.json
python -m uvicorn main:app --host 127.0.0.1 --port 8090
```

The Functions proxy `POST /invokeAi` (`../backend/functions/src/ai.ts`) is the
only client-facing entry point. It requires a verified student Bearer token,
blocks calls while a quiz attempt is active, validates the active content
version and course/lesson access, rate-limits per student, forwards with
`X-Internal-Token`, applies an 8-second timeout, and degrades to
`503 SERVICE_UNAVAILABLE` on outage or malformed responses.
