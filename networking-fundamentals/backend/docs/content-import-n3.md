# N3-04/N4-02A - Validated importer, authored banks, publish, and rollback

This document is the contract for `functions/scripts/content-import.cjs`
(pure validation and lifecycle helpers) and `functions/scripts/import-content.cjs`
(the CLI). N3-03 owns the public bytes; N3-04 owns validation, mapping,
protected writes, staging, preview, publishing, and rollback.

## 1. One command at a time

Run from `networking-fundamentals/backend/functions`:

```powershell
node scripts/import-content.cjs validate --version v004
node scripts/import-content.cjs stage --version v004
node scripts/import-content.cjs preview --version v004
node scripts/import-content.cjs publish --version v004 --actor admin
node scripts/import-content.cjs rollback --version v004 --restore v001 --actor admin
```

Options: `--content`, `--protected`, `--asset-dir`, `--project`, `--restore`.
Validation failures exit with code 2 and print every error; no write happens.
The default project is `demo-networking-p1` and the default version is `v004`.

## 2. Sources

| Source | Visibility | Contents |
|---|---|---|
| `backend/content/*.json` and `media/*.svg` | public, Git-managed | manifest, catalog, 6 courses, 12 lessons, 12 original SVGs; zero published video sections |
| `functions/scripts/import-data/checkpoint-keys.csv` | server-only | `lessonId,correctOptionId,explanationEn,explanationAr` (12 rows) |
| `functions/scripts/import-data/quiz-answers.csv` | server-only, legacy compatibility | `quizId,correctOptionId,bankSize` (18 rows); retained during migration |
| `functions/scripts/import-data/question-banks-manifest.json` | server-only | 18 authored-bank records, counts, checksums, and update timestamps |
| `functions/scripts/import-data/question-banks/*.json` | server-only | 12 lesson banks (12 questions each) and 6 final banks (30 questions each) |

The CSV files are deliberately **outside** `backend/content`, which must remain
answer-free. CSV parsing is strict: quoted fields, doubled quotes, LF or CRLF,
even column counts, and a header row.

The authored JSON banks are the source of quiz questions. The importer no
longer constructs questions from checkpoint rows. The protected manifest must
reference exactly the 18 bank files; missing or unreferenced JSON files fail
validation. Question content is canonicalized by recursively sorting object
keys (array order is preserved) and hashed with SHA-256. The checksum covers
complete question records, not only IDs or counts.

## 3. Validation gate (before any write)

`validateSources()` rejects the import unless all of the following hold:

- manifest `formatVersion == 1`, all files on disk are declared, every
  course/lesson/catalog version equals `manifest.contentVersion`;
- exactly 6 approved courses with `order` 1..6 and unique IDs;
- at least 12 approved lessons, at least 2 per course, contiguous order,
  matching ID prefixes, and exact `lessonIds` agreement;
- every localized field is a non-empty `{en, ar}` pair; sections are ordered
  and unique, image assets exist (currently one original SVG per lesson), no
  unverified video is published, and any video section schema uses 11-character
  YouTube IDs with bilingual fallback;
- every `finalQuizId` and `quizId` resolves to the derived lesson/final quiz;
- each of the 18 quizzes has a corresponding authored bank with the expected
  mapping and bank size (12 available questions for lessons, 30 for finals),
  while each public quiz projects the separate attempt draw size (10 for
  lessons, 20 for finals);
- each authored question has 2–4 unique options, exactly one valid
  `correctOptionId`, complete bilingual fields, an allowed difficulty, and a
  `sourceRef` resolving to an actual lesson section;
- each bank checksum matches its complete canonical question content;
- the legacy quiz-answer rows remain internally valid during migration;
- every lesson checkpoint has exactly one private key whose correct option is
  one of the public options;
- no client-readable document contains `correctOptionId`, `correctOptionIds`,
  `explanation`, or `review`.

Error codes include `MISSING_FIELD`, `DUPLICATE_ID`, `DUPLICATE_OPTION_ID`,
`BROKEN_REFERENCE`, `BANK_TOO_SMALL`, `CHECKSUM_MISMATCH`,
`INVALID_OPTION_COUNT`, `INVALID_DIFFICULTY`, `MISSING_PRIVATE_KEY`,
`PROTECTED_LEAK`, `MANIFEST_MISMATCH`, and `BROKEN_ORDER`. Errors carry a source
path so a reviewer can fix the exact file. A valid import of the current tree
is 391 documents: 1 version, 6 courses, 12 lessons, 18 quizzes, 18 banks, 324
questions, and 12 checkpoint keys.

## 4. Mapping and asset handling

- `courses/{id}.json` -> `contentVersions/{v}/courses/{id}`
- `lessons/{id}.json` -> `contentVersions/{v}/courses/{courseId}/lessons/{id}`
- section `asset` -> `imageUrl`; the guarded video mapping `videoId` ->
  `videoUrl` (`https://www.youtube.com/watch?v={videoId}`) with `fallback`
  preserved remains supported but is exercised by a synthetic test fixture
  because the published tree currently has no video sections;
- checkpoint public question/options stay on the lesson; the answer is written
  only to `.../lessons/{id}/private/checkpointKey`;
- authored quiz banks and every question are written only under
  `contentVersions/{v}/quizBanks/**`.

SVG bytes are copied by `publishAssets()` into
`functions/.local/content-assets/{v}/...` and verified by SHA-256. The local
`serve-assets.cjs` server exposes them on port 8081 so an emulator device can
load the mapped `imageUrl`. Set `CONTENT_ASSET_BASE_URL` to the laptop IP during
local verification; a deployed environment supplies its HTTPS Storage origin.
`firestore.rules` still denies all client access to `private/**`, `quizBanks/**`,
and `aiSections/**`, and is unchanged by N3-04. N3-05 later generates the
server-only `aiSections/**` documents from the published version; see
`ai-export-n3.md`.

## 5. Lifecycle transactions

- `stage`: validate, upload assets, then batch-write the version with
  `status: "staging"` and `validation.ok: true`. The active pointer is not
  touched, so clients cannot see the new version.
- `publish`: one Admin transaction requires staging status and `validation.ok`,
  then sets the new version `published`, moves
  `system/publishedContentVersion` with `previousContentVersion`, and archives
  the old version. Content documents are never rewritten.
- `rollback`: one Admin transaction requires the named version to be active,
  moves the pointer back, marks the bad version `rolledBack`, and marks the
  restored version `published` with `rollbackOf: badId`.
- A rejected publish/rollback performs no writes; `NOT_VALIDATED`,
  `NOT_STAGING`, `NOT_ACTIVE`, and missing-document errors are fail-closed.

## 6. Verification

```powershell
cd networking-fundamentals\backend
npm run content:import:test     # 21 tests, own namespace demo-networking-contentimport
node --test .\tests\content.n3.test.mjs
cd functions
npm run build
npm run lint
npm run content:import:validate -- --version v004
```

The N4-02A focused importer suite covers authored-bank loading, missing and
unexpected files, duplicate IDs and manifest references, mapping, source
references, bilingual/schema defects, canonical checksum changes, protected
paths, staging invisibility, atomic publish, failed publish, atomic rollback,
and failed rollback.

Executed evidence (2026-12-26): the focused suite passed 21/21 tests,
`tests/content.n3.test.mjs` passed 19/19, and `tests/content-read.n3.test.mjs`
passed 34/34 against the local Firestore emulator. CLI validation for `v004`
reported 6 courses / 12 lessons / 18 quizzes / 12 checkpoint keys / 324 questions
/ 391 documents / 12 assets with checksum
`3780df059b726240ac056253069ea7672e2d4a03e483e3010b9f3c9d6dd0ffe7`.
The importer test suite uses a synthetic video section fixture to keep
`videoId` -> `videoUrl` and fallback mapping covered while the published tree
contains 12 original SVGs and zero external videos. The legacy CSV files remain
in place and are not deleted by this migration.

Course 04 remains structurally imported with its previously documented
educational limitation: its concise lessons create repeated objectives, and
`q009` retains the unresolved single-source traceability issue. N4-02A does not
expand that curriculum or silently change that bank.
