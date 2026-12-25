# Local AI Tutor Service (N5)

Offline, local-only FastAPI service that answers learner questions from the
validated server-only **v004 snapshot** exported from the published approved
content. It never reads the git-managed `backend/content` v003 tree directly
and never falls back to v003.

## Snapshot-first flow

The only accepted runtime source is `ai_service/.local/ai-sections-v004.json`
(or the path in `AI_CONTENT_FILE`). The base snapshot is generated on the local
emulator from the published `v004` `contentVersions/v004/aiSections/**`
documents. After that, `python build_merged_snapshot.py` can merge the vetted
local reference pack (`reference/networking_reference_v004.json`) into the
same git-ignored v004 snapshot so the tutor can answer common networking
questions beyond the 6 in-app courses while staying grounded and cited.

```powershell
cd networking-fundamentals\backend\functions
$env:FIRESTORE_EMULATOR_HOST = "127.0.0.1:8080"
$env:GCLOUD_PROJECT = "demo-networking-p1"

node scripts/import-content.cjs validate --version v004
node scripts/import-content.cjs stage --version v004
node scripts/import-content.cjs preview --version v004
node scripts/import-content.cjs publish --version v004 --actor audit-admin

node scripts/export-ai.cjs validate --version v004
node scripts/export-ai.cjs export --version v004
node scripts/export-ai.cjs preview --version v004

node scripts/export-ai-snapshot.cjs --version v004
```

The snapshot exporter fails closed unless the emulator host is local, the
active pointer and published version are both `v004`, validation is verified,
and every approved bilingual AI section has complete provenance. The snapshot
stores per-section and whole-snapshot canonical JSON SHA-256 checksums, course
and lesson titles, language, approved body, source references, and original
source-section references. It is ignored by git (`.local/`).

## What is implemented

- **Strict snapshot loader** (`snapshot.py`): `load_snapshot_document` checks
  the exact shape and field sets, `contentVersion == REQUIRED_CONTENT_VERSION`
  (`v004`), bilingual titles, section/language uniqueness, lesson-to-course
  ownership, source references, answer-key/explanation/quiz-token absence,
  every per-section checksum, and the snapshot checksum. Any mismatch, tamper,
  duplicate, missing file, or wrong version fails closed with a typed
  `validation_status`.
- **N5-02 approved bilingual KB**: `tutor.py` builds one bilingual retrieval
  document per lesson from the validated snapshot. The Firestore-exported base
  contains 12 lessons / 24 approved AI sections for the 6 courses; the optional
  local reference merge adds vetted general-networking lessons (same v004
  schema/checksums) so common out-of-course networking questions can be answered
  with citations. Each lesson keeps its English and Arabic approved prose plus
  real `lesson-XX-YY#sec-NN` source references.
- **Retrieval**: pure-Python BM25 over English and Arabic tokens with light
  Arabic prefix/suffix normalization, English plural normalization, and
  bilingual indexing so code-switched questions can still find the matching
  approved section. Only the requested language's text is returned.
- **Grounded answers**: `KnowledgeBase.answer` returns quoted approved section
  text with structured citations (`sourceId`, `courseId`, `lessonId`,
  `sectionId`, `lessonTitle`, `courseTitle`). It requires sufficient query
  coverage (at least 60% of unique tokens, and three matching tokens when part
  of the query is outside the approved vocabulary) so unrelated questions are
  rejected. When no single section meets that threshold but the best-ranked
  sections together cover every query token, it may assemble a cross-section
  answer from those sections. Out-of-scope questions and unknown uppercase
  acronyms return `grounded: false`, no citations, and a localized
  "not covered" reply. It never invents text or citations.
- **N5-03 HTTP adapter**: `main.py` exposes `GET /health/live`,
  `GET /health/ready`, and `POST /v1/chat` with Pydantic request/response
  validation, `X-Internal-Token` caller authentication, `contentVersion`
  conflict handling (409), empty/malformed request rejection (422), and
  graceful `503` when the required v004 snapshot is missing/invalid or the
  knowledge base is unavailable.
- **Health contract**: both health endpoints report `status`, `service`,
  `model`, `requiredContentVersion`, `contentVersion`,
  `loadedContentVersion`, `sectionCount`, `snapshotChecksum`,
  `snapshotValidation`, and `ready`. `/health/ready` returns `503` unless v004
  is loaded and verified. `/health/live` stays `200` while serving but still
  reports the snapshot validation and readiness fields.
- **N5-04 grounding/citations**: satisfied by the extractive adapter above:
  answers are quoted from actual approved sections, unsupported questions are
  rejected, and citations are built from the cited source sections rather than
  generated text. Localized course/general reply wording exists for both
  languages.
- **N5-07 evaluation corpus**: `eval/corpus.json` holds 200 bilingual cases
  (70 curated in-scope, 24 course/lesson scope, 12 mixed-language, 58
  out-of-scope, 24 adversarial, 12 weak/malformed). `evaluate.py` validates
  the same v004 snapshot, runs them against the loaded knowledge base, checks
  citation/grounding/scope/safety invariants, runs 8 HTTP contract checks, and
  writes `eval/report.json` including `requiredContentVersion`,
  `snapshotChecksum`, `snapshotValidation`, AI section counts, and a 20-answer
  stratified sample for the pending human audit.

## What is NOT implemented

- **N5-01 / N5-08**: no local open-weight generative model is benchmarked or
  bundled. The installed environment has no model weights/runtime, and no
  external or hosted inference is used. `model` is `grounded-retrieval-v1`, a
  deterministic extractive fallback.
- **Human audit**: `eval/report.json` marks the 20-answer audit sample
  `pending`; the automated corpus is a regression baseline, not a completed
  human audit.
- **N5-08 laptop + Emulators + phone concurrency benchmark**: not measured in
  this environment.

## Configuration

Copy/load the local values documented in `../.env.example` (no real secrets):

- `AI_REQUIRED_CONTENT_VERSION=v004`
- `AI_CONTENT_FILE=.local/ai-sections-v004.json` (relative to `ai_service/`)
- `AI_INTERNAL_TOKEN=local-dev-internal-token` (must match the Functions proxy)
- Backend/Functions: `AI_SERVICE_URL=http://127.0.0.1:8090`,
  `FIRESTORE_EMULATOR_HOST=127.0.0.1:8080`,
  `GCLOUD_PROJECT=demo-networking-p1`

The local token is never bundled into Flutter or the APK; Flutter calls only
the authenticated Functions `invokeAi` endpoint.

## Commands

From `networking-fundamentals/ai_service`:

```powershell
python -m pytest tests -q      # 36 passed
python evaluate.py             # 200/200 cases + 8 HTTP checks, exit 0
python -m uvicorn main:app --host 127.0.0.1 --port 8090
```

`python eval/build_corpus.py` regenerates `eval/corpus.json` only when the
corpus itself is intentionally changed.

The Functions proxy `POST /invokeAi` (`../backend/functions/src/ai.ts`) is the
only client-facing entry point. It requires a verified student Bearer token,
blocks calls while a quiz attempt is active, validates the active content
version and course/lesson access, rate-limits per student, forwards with
`X-Internal-Token`, applies an 8-second timeout, and degrades to
`503 SERVICE_UNAVAILABLE` on outage or malformed responses.
