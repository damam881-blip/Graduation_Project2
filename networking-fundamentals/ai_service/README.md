# Local AI Tutor Service (N5)

Offline, local-only FastAPI service that answers learner questions from the
validated server-only **v004 snapshot** exported from the published approved
content. It never reads the git-managed `backend/content` v003 tree directly
and never falls back to v003.

## Snapshot-first flow and curated knowledge base

The approved course runtime source is `ai_service/.local/ai-sections-v004.json`
(or the path in `AI_CONTENT_FILE`). The base snapshot is generated on the local
emulator from the published `v004` `contentVersions/v004/aiSections/**`
documents. `python build_merged_snapshot.py` can still merge the older local
reference pack (`reference/networking_reference_v004.json`) into the same
git-ignored v004 snapshot, but the curated knowledge base below is loaded
separately and is the default broad-answer source.

The git-managed curated knowledge base lives in
`ai_service/knowledge_sources/networking/` and is loaded by default through
`AI_CURATED_KNOWLEDGE_DIR`. It contains 22 original English networking domain
files with section-level references, a 175-entry English-Arabic glossary for
query expansion, a 53-source registry, observed URL verification (52/53
reachable; `cisa-home` HTTP 403), and SHA-256 manifests/checksums. At runtime
the service indexes its learner sections into SQLite/FTS5 (157 sections / 173
chunks) and merges retrieved contexts with the v004 snapshot. Arabic questions
are expanded through the glossary to English curated sections and searched
cross-language, so Arabic answers cite the curated knowledge base instead of
only the smaller Arabic course snapshot. Only text is stored in SQLite; no
binary media is stored in SQLite or Firestore.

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
- **Retrieval**: SQLite/FTS5 BM25 over the v004 snapshot, optional local
  reference files, and the 22-domain curated knowledge pack, with light Arabic
  normalization, English plural variants, glossary term/domain expansion, and
  cross-language merging for Arabic questions. Retrieval returns section-level
  `sourceRef` citations (`kb:<domain>#<anchor>` for curated sections,
  `lesson-XX-YY#sec-NN` for snapshot sections).
- **RAG service + optional Qwen3**: `rag/service.py` stores chat sessions,
  messages, and citations in SQLite; when `LOCAL_LLM_URL` points at a running
  local `llama-server` it generates answers from retrieved context, otherwise
  it falls back to the deterministic grounded adapter. `rag/llm.py` also
  provides `generate_direct` (no retrieved context, same Qwen3 payload
  settings) for the direct-vs-RAG baseline. Citations always come from
  retrieval metadata, never from model-generated text.
- **Grounded fallback answers**: the legacy `KnowledgeBase.answer` extractive
  path remains available when RAG is disabled/injected off; it returns quoted
  approved section text with structured citations (`sourceId`, `courseId`,
  `lessonId`, `sectionId`, `lessonTitle`, `courseTitle`), rejects out-of-scope
  questions with `grounded: false` and no citations, and never invents text or
  citations.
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

- **Model bundling**: no GGUF model or `llama-server` binary is committed to
  the repository. This laptop has verified local paths
  `D:\LocalAI\models\Qwen3-0.6B-Q4_K_M.gguf` and
  `D:\LocalAI\llama.cpp\llama-server.exe`; without them the service runs the
  deterministic fallback. No external or hosted inference is used.
- **Human audit**: `eval/report.json` marks the 20-answer audit sample
  `pending`; the automated corpus and the new retrieval/direct-vs-RAG reports
  include raw outputs for human review but are not completed expert audits.
- **N5-08 laptop + Emulators + phone concurrency benchmark**: not measured in
  this environment.
- **Multimedia**: zero verified external videos are published; the lesson
  reader has no video player and shows fallback text for video sections.

## Configuration

Copy/load the local values documented in `../.env.example` (no real secrets):

- `AI_REQUIRED_CONTENT_VERSION=v004`
- `AI_CONTENT_FILE=.local/ai-sections-v004.json` (relative to `ai_service/`)
- `AI_INTERNAL_TOKEN=local-dev-internal-token` (must match the Functions proxy)
- `AI_DB_PATH=data/ai_tutor.db` (local SQLite, git-ignored)
- `AI_CURATED_KNOWLEDGE_DIR=knowledge_sources/networking` (22-domain pack)
- `LOCAL_LLM_URL=http://127.0.0.1:8088` and
  `LOCAL_LLM_MODEL=Qwen3-0.6B-Q4_K_M.gguf` (optional local Qwen3; unset to
  force deterministic fallback)
- Backend/Functions: `AI_SERVICE_URL=http://127.0.0.1:8090`,
  `FIRESTORE_EMULATOR_HOST=127.0.0.1:8080`,
  `GCLOUD_PROJECT=demo-networking-p1`

The local token is never bundled into Flutter or the APK; Flutter calls only
the authenticated Functions `invokeAi` endpoint.

## Commands

From `networking-fundamentals/ai_service`:

```powershell
python -m pytest tests -q
python evaluate.py
python -X utf8 scripts\evaluate_retrieval.py
python -X utf8 scripts\evaluate_direct_vs_rag.py --base-url http://127.0.0.1:8088 --model Qwen3-0.6B-Q4_K_M.gguf
python -m uvicorn main:app --host 127.0.0.1 --port 8090
```

See `RUN_LOCAL.md` in this folder for the exact CPU-only Qwen3 server command,
environment variables, executed verification results, and known limitations.

`python eval/build_corpus.py` regenerates `eval/corpus.json` only when the
corpus itself is intentionally changed.

The Functions proxy `POST /invokeAi` (`../backend/functions/src/ai.ts`) is the
only client-facing entry point. It requires a verified student Bearer token,
blocks calls while a quiz attempt is active, validates the active content
version and course/lesson access, rate-limits per student, forwards with
`X-Internal-Token`, applies an 8-second timeout, and degrades to
`503 SERVICE_UNAVAILABLE` on outage or malformed responses.
