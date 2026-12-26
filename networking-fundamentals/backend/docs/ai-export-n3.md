# N3-05 / N5 - Approved AI Knowledge Exporter and v004 Snapshot

This document is the contract for `functions/scripts/ai-export.cjs` (pure
validation/build + Admin SDK write helpers), `functions/scripts/export-ai.cjs`
(the CLI), `functions/scripts/ai-snapshot.cjs` (deterministic snapshot builder),
and `functions/scripts/export-ai-snapshot.cjs` (snapshot CLI). It implements
data-model §5.9 and schema-lock V-11 and generates the server-only snapshot
consumed by the local Python AI service.

**Status:** implemented and verified (2026-11-18 exporter; 2026-12-25 v004
snapshot/provenance extension).

---

## 1. Before / after

| Item | Before | After |
|---|---|---|
| AI source in imported versions | none for `v004`; only fixture placeholders in `v001` | generated from the published version's approved lesson prose |
| Answer-key boundary | documented (V-10/V-11) | enforced by an export validator before any write |
| Version pin | documented | active pointer resolved, version status must be `published` |
| Client read path | D-09 direct SDK reads | **unchanged**; `aiSections/**` still denied by rules |
| Local AI input | git-managed v003 content tree | validated server-only `v004` snapshot derived from exported `aiSections/**`; no v003 fallback |
| External AI | forbidden | still none; this is a local, server-side export |

No schema, index, `firestore.rules`, Functions endpoint, or D-09 read-path
change is made by N3-05.

---

## 2. One command at a time

Run from `networking-fundamentals/backend/functions` with a local emulator
environment (`FIRESTORE_EMULATOR_HOST=127.0.0.1:8080`,
`GCLOUD_PROJECT=demo-networking-p1`):

```powershell
node scripts/import-content.cjs validate --version v004
node scripts/import-content.cjs stage --version v004
node scripts/import-content.cjs preview --version v004
node scripts/import-content.cjs publish --version v004 --actor audit-admin

node scripts/export-ai.cjs validate --version v004
node scripts/export-ai.cjs export --version v004
node scripts/export-ai.cjs preview --version v004

node scripts/export-ai-snapshot.cjs --version v004
```

Options: `--version` (defaults to `system/publishedContentVersion.contentVersion`
for `export-ai`; the snapshot CLI requires `--version`, normally `v004`),
`--project` (defaults to `demo-networking-p1`). `validate` and `preview` are
read-only. `export` writes only under
`contentVersions/{version}/aiSections/{sectionId}`. The snapshot CLI writes
`ai_service/.local/ai-sections-v004.json` by default; `.local/` is git-ignored.

Validation/write failures print JSON errors and exit with code 2. Unexpected
errors exit with code 1. Re-running `export` writes the same documents and the
same checksum (idempotent); it does not delete stale section IDs.

The snapshot CLI fails closed when `FIRESTORE_EMULATOR_HOST` is missing or
non-local, the active pointer is not the requested version, the version is not
published or not validated, sections are missing/duplicate/unapproved, or
provenance/checksums do not match.

---

## 3. Source and trust boundary

The exporter reads only path-scoped course and lesson documents from one
published version:

- `contentVersions/{version}/courses/{courseId}`
- `contentVersions/{version}/courses/{courseId}/lessons/{lessonId}`

It never reads `quizBanks/**`, `.../private/**`, checkpoint keys, or the
protected CSV sources. Public lesson metadata such as `quizId` and `checkpoint`
may exist in the source document but is **ignored**, never copied.

`buildAiSections()` fails closed when:

- the version ID does not match `^v\d{3}$` or the version is not `published`;
- a course or lesson is not `approved` or carries a different `contentVersion`;
- a bilingual title or summary is missing, or a lesson has no approved prose
  in either language;
- a source document contains `correctOptionId(s)`, `correctAnswer(s)`,
  `explanation`, `review`, `quizBank(s)`, or `bankSize`;
- a generated section contains any assessment key, a `quiz-c0N-...` ID, or a
  correct-answer/explanation token;
- an AI section ID or language is invalid, or a section ID is duplicated;
- a contributing approved text/example section lacks a valid `sectionId`
  (`INVALID_SOURCE_REF`), so provenance cannot be truthful.

The generated section contains these §5.9 fields plus truthful provenance:

| Field | Rule |
|---|---|
| `sectionId` | `ai-c0N-l0M-001` (en) or `-002` (ar) |
| `contentVersion` | pinned `v004` |
| `courseId`, `lessonId` | copied from the approved source |
| `courseTitle`, `lessonTitle` | localized `{en, ar}` titles copied from approved source metadata |
| `language` | `en` or `ar` |
| `body` | localized summary + approved text/example prose + image/video alt, caption, or fallback; Markdown markers and links stripped |
| `sourceRef` | `{lessonId}#sections` |
| `sourceSectionRefs` | ordered unique `{lessonId}#sec-NN` references for exactly the source sections contributing to this language body |
| `order` | `(lesson.order - 1) * 2 + 1|2` (stable bilingual ordering) |
| `approved` | always `true` |
| `sourceChecksum` | SHA-256 of the canonical approved source section used to build the body |
| `checksum` | SHA-256 of the canonical section object without the checksum |

The export checksum is SHA-256 over the ordered list of section paths and
section checksums at the pinned version.

The snapshot builder reads the verified `aiSections/**` documents at the pinned
`v004` version and writes a canonical JSON snapshot with `snapshotFormatVersion`,
`contentVersion`, `model`, `sectionCount`, `sections`, and `snapshotChecksum`
(SHA-256 over the canonical top-level fields without `snapshotChecksum`). Each
section includes `aiSectionId`, `contentVersion`, `courseId`, `courseTitle`,
`lessonId`, `lessonTitle`, `language`, `body`, `sourceRef`,
`sourceSectionRefs`, `order`, `approved`, `sourceChecksum`, and `checksum`.
The Python loader in `ai_service/snapshot.py` independently validates the same
shape, checksums, v004 equality, bilingual pairs, uniqueness, and forbidden
assessment tokens.

---

## 4. Result and evidence (2026-11-18 exporter; 2026-12-25 v004 snapshot)

CLI against the isolated namespace `demo-networking-aiexport-cli` with one
published course and one approved lesson:

- `validate`: `ok: true`, 1 course / 1 lesson / 2 sections.
- `export`: `written: 2`, `batches: 1`, checksum `dab859ab...9678e41` (same
  value produced by `validate` for the same pinned input).
- `preview`: `sectionCount: 2`, `languages: ["ar", "en"]`, orders `1` and `2`.

v004 import/export/snapshot on the local emulator (`demo-networking-p1`):

- `import-content`: 6 courses, 12 lessons, 18 quizzes, 324 questions; content
  checksum `37d8aeea...`.
- `export-ai`: 24 approved AI sections (12 lessons × en/ar), `written: 24`,
  export checksum `a3aff2b2...`.
- `export-ai-snapshot --version v004`: `sectionCount: 24`,
  `snapshotChecksum=7256304bd2ad127847496f7ed71d5e34c1027400bd1d645b010689458b902769`.

`backend/tests/ai-export.n3.test.mjs` **10/10** in namespace
`demo-networking-aiexport` proves: bilingual section shape and ID grammar,
course/lesson titles and real `sourceSectionRefs` provenance, `INVALID_SOURCE_REF`
for a missing source section ID, no `quiz-c01`/`checkpoint`/`correctOptionId`/
`correctAnswer`/`explanation` tokens, plain-text Markdown stripping,
deterministic checksum, fail-closed on an unapproved lesson or a leaked answer
key, Admin SDK writes only to the pinned `aiSections/**` path, idempotent
re-export, client read denial under the real rules while the D-09 lesson read
remains allowed, and fail-closed on a non-published version.

`backend/tests/ai-snapshot.test.mjs` **5/5** proves deterministic snapshot and
checksums, fail-closed missing sections/version mismatch/bad provenance,
refusal to run without a local emulator host, and snapshot generation only from
a published validated v004 namespace.

Add the suites to the backend regression command:

```powershell
cd E:\Graduation_Project2_GitHub\networking-fundamentals\backend
npm run ai:export:test
npm run ai:snapshot:test
```

---

## 5. Not done / remaining risks

- No automatic export or snapshot trigger is installed. Run `export-ai` after a
  version is published (and again if its approved prose changes), then run
  `export-ai-snapshot --version v004` before starting the AI service.
- Removing a lesson from a later version does not delete its earlier AI
  sections; old versions remain pinned and server-only. Cleanup would require
  an explicit admin retention decision.
- The human audit sample in `ai_service/eval/report.json` remains `pending`
  until a reviewer scores it.
