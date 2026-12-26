# N3-03 - Git-Managed Bilingual Content

**Task:** N3-03 - store the approved bilingual course content in Git with stable IDs, a `contentVersion`, public media, a guarded optional video fallback schema, and no protected assessment data.
**Status:** implemented and verified; multimedia audit refreshed **2026-12-26**.
**Tree:** `backend\content\` (32 content files excluding README: manifest, catalog, 6 courses, 12 lessons, 12 original SVGs).
**Validator:** `backend\tests\content.n3.test.mjs` (19 tests; no emulator required; latest run 19/19 passed).
**Tier rules:** `backend\content\README.md`.
**Catalog contract:** `backend\docs\catalog-n3.md`.
**Read contract:** `backend\docs\content-read-n3.md` (D-09).
**Prerequisite:** none (static validation).

---

## 1. Before / after

| Item | Before (N3-01/N3-02) | After (N3-03) |
|---|---|---|
| Content source | Catalog literals inside `scripts\catalog.cjs`; fixtures seeded placeholder sections | Git tree in `backend\content`; catalog is a loader over `content\catalog.json` |
| Languages | English + Arabic names only | Full bilingual lesson bodies, checkpoints, captions, fallbacks |
| Lesson bodies | Placeholder sections built by the fixture script | 12 authored lessons, 3–4 sections each, Markdown-in-JSON |
| Media | None | 12 original deterministic SVGs (one per lesson), declared in the manifest |
| Video | None | 0 published video sections; video schema and bilingual fallback remain guarded and covered by a synthetic importer fixture |
| Versioning | `v001` used by rules tests | `v003`, `formatVersion: 1`, declared in the manifest |
| Protected data | Rules-only guarantee | Machine-checked: public tree cannot contain answer keys |
| Validation | Catalog shape only | 19-test byte/schema/reference/protection suite |

No schema, rules, index, or Functions source change. `catalog.cjs` now reads the tree instead of duplicating it.

---

## 2. Layout and single source

```
backend\content\
  manifest.json               contentVersion v003, formatVersion 1, languages, file list
  catalog.json                compact course/lesson catalog consumed by catalog.cjs
  courses\course-01..06.json  course metadata, finalQuizId, lessonIds
  lessons\lesson-NN-NN.json   sections, checkpoint question, quizId
  media\*.svg                 12 original diagrams; one image section per lesson
  README.md                   authoring rules (not imported)
```

`functions\scripts\catalog.cjs` requires `../../content/catalog.json` and maps
the `{en, ar}` objects to the `[en, ar]` arrays used by the fixture seeder and
the N3-01 catalog tests. `tests\content.n3.test.mjs` asserts that this loader
returns exactly the tree's data, so the catalog cannot drift.

The tree has 6 courses x 2 lessons = 12 lessons, matching the locked catalog.
Course and lesson IDs, order, and English/Arabic titles are unchanged from
N3-01 (D-10); only new fields (sections, checkpoint, media, version) were added.

---

## 3. Content tiers

| Tier | Contents | Storage | Client access |
|---|---|---|---|
| Public approved content | course/lesson metadata, Markdown bodies, images, video refs, checkpoint question + options | this tree -> `contentVersions/**` | read under N2-04 rules |
| Server-only approved content | AI source sections | outside this tree; exporter is N3-05 | denied |
| Protected assessment data | quiz-bank questions, `correctOptionIds`, explanations, checkpoint key | outside this tree; importer is N3-04 | always denied |

The public tree deliberately includes the checkpoint **question and options**
but not the correct option. The correct option is written by N3-04 to
`.../lessons/{lessonId}/private/checkpointKey`, which N2-04 denies to every
client and N3-02 proves is denied.

**Machine-checked rule:** `content.n3.test.mjs` scans every JSON file for
`correctOptionId(s)`, `explanation`, `quizBank`, `checkpointKey`, `answerKey`,
`review`, and a `"questions"` array. Any match fails the suite. There is no
allow-list, so protected data cannot be added to this tree by accident.

---

## 4. Lesson schema (public projection)

Each lesson file maps one-to-one to
`contentVersions/{v}/courses/{courseId}/lessons/{lessonId}` (data-model section 5.4):

| Content field | Firestore field | Notes |
|---|---|---|
| `lessonId`, `courseId`, `order` | same | doc ID equals `lessonId` |
| `title`, `summary` | same | `{en, ar}` |
| `estimatedMinutes` | same | positive integer |
| `sections[]` | same | ordered; see below |
| `checkpoint` | same | question + options only |
| `quizId` | same | `quiz-cNN-l0M` |
| `status` | same | `"approved"` |
| `contentVersion` | same | `v003` |

**Section shapes**

| `type` | Required keys |
|---|---|
| `text` | `order`, `sectionId`, `type`, `text {en, ar}` |
| `example` | `order`, `sectionId`, `type`, `text {en, ar}` |
| `image` | `order`, `sectionId`, `type`, `asset`, `alt {en, ar}`, `caption {en, ar}` |
| `video` | `order`, `sectionId`, `type`, `provider`, `videoId`, `unlisted`, `caption {en, ar}`, `fallback {en, ar}` |

**Checkpoint shape:** `checkpointId` (`cp-01`), `afterSectionId`, `question
{en, ar}`, `options[2..6]` (`optionId` `a`..`f`, `text {en, ar}`),
`maxRetries: null`. No answer field.

Every lesson has at least one `text` section and exactly one original SVG
`image` media block. The 12 lessons total 47 sections across 32 content files.
The lesson remains readable if the local image fails to load.

---

## 5. Media and video policy (audited 2026-12-26)

- All 12 lessons contain one original local SVG under `media\`, declared in
  `manifest.media`, and referenced by relative POSIX `asset` paths. A media
  file that is not referenced fails the agreement check, and a referenced asset
  that is missing or undeclared fails the suite.
- The original two diagrams (`network-diagram.svg` in `lesson-01-01` and
  `ipv4-octets.svg` in `lesson-02-01`) were preserved. Ten new original
  diagrams were added: `topologies-comparison.svg`, `nat-private-public.svg`,
  `subnet-mask.svg`, `vlsm-plan.svg`, `switch-mac-learning.svg`,
  `routing-longest-prefix.svg`, `dns-dhcp-flow.svg`, `http-email-flow.svg`,
  `defense-in-depth.svg`, and `troubleshooting-flow.svg`.
- SVGs must start with `<svg`, declare the SVG namespace and a `viewBox`, end
  with `</svg>`, and contain no `<script`.
- The pre-existing `lesson-01-02` section contained only an unavailable
  placeholder video ID (`00000000000`), not a real source. It was replaced in
  place by `topologies-comparison.svg` as `sec-02`; all other existing section
  IDs were preserved.
- **Published video count is 0.** No verified source, license, or transcript
  was available, and `ffmpeg` is unavailable. No video URL/ID was invented.
  The guarded video schema remains: `provider: "youtube"`, an 11-character
  `videoId`, `unlisted`, bilingual `caption`, and bilingual `fallback`.
  `content-import.n3.test.mjs` uses a synthetic video fixture to preserve
  `provider` + `videoId` -> `videoUrl` and fallback mapping coverage. The
  Flutter lesson reader currently has no video player and renders the fallback
  text for video sections.
- `caption` and `alt` are required in both languages for images so the content
  is usable without the media and screen readers have a label.

---

## 6. Source to Firestore mapping (for N3-04)

| Source | Target |
|---|---|
| `courses/{courseId}.json` | `contentVersions/{v}/courses/{courseId}` |
| `lessons/{lessonId}.json` | `contentVersions/{v}/courses/{courseId}/lessons/{lessonId}` |
| section `asset` | `imageUrl` after upload (keep `sectionId`, `alt`, `caption`) |
| section `videoId` + `provider` | `videoUrl` = `https://www.youtube.com/watch?v={videoId}` |
| checkpoint | public `checkpoint` field, unchanged |
| version metadata | `contentVersions/{v}` (`status`, counts) and `system/publishedContentVersion` |

N3-04 owns: schema validation before write, asset upload, bank/checkpoint-key
writes to server-only paths, publish/rollback, and pointer movement. N3-03 only
defines the bytes and proves they are safe to import.

---

## 7. contentVersion and formatVersion

- This tree is `contentVersion: "v003"` with `formatVersion: 1`.
- The version is declared once in `manifest.json` and copied into every course
  and lesson file; the suite rejects a mismatch.
- The Flutter client resolves the active version from
  `system/publishedContentVersion` at runtime (N3-02) and must never hard-code
  `v003`.
- `formatVersion` changes only for a breaking schema change. An unknown value
  is rejected by the client rather than partially rendered.
- A new publish is a new directory (`v004`, ...); IDs are never reused.

---

## 8. Verification evidence

```
node --test .\tests\content.n3.test.mjs
  tests 19, pass 19, fail 0
```

The suite proves:

1. manifest `v003` / `formatVersion 1` / `en,ar`;
2. every manifest path exists and the tree has no orphan files;
3. all 32 content files are UTF-8 without BOM, LF-only, newline-terminated;
4. course schema, order, `finalQuizId`, and locked IDs;
5. lesson schema, course ownership, order, and `quizId`;
6. contiguous unique section IDs per lesson;
7. section types and their required keys;
8. text presence and exactly one original SVG media block per lesson;
9. image existence, manifest agreement, and SVG shape;
10. video schema remains guarded, but no unverified video is published;
11. checkpoint public-only projection and option rules;
12. no protected assessment token in any JSON file;
13. `catalog.json` equals the course and lesson files;
14. no reused course/lesson/quiz/option ID;
15. schema-lock ID grammars;
16. every bilingual pair is complete and free of placeholders;
17. per-file size caps (4 KB course, 16 KB lesson, 32 KB catalog);
18. `catalog.cjs` derives exactly this tree;
19. manifest media count is 12 and all 12 referenced assets are declared.

Fixture isolation: the suite reads files only and never touches an emulator
namespace, so `demo-networking-p1` is unaffected.

---

## 9. Acceptance criteria

| Criterion | Evidence | Status |
|---|---|---|
| Content stored in Git | 32 content files (excluding README) under `backend\content` | PASS |
| Unique stable IDs | ID grammar + uniqueness subtests | PASS |
| `contentVersion` | manifest + per-document + mismatch checks | PASS |
| Bilingual EN/AR | recursive bilingual-pair check | PASS |
| Media + guarded optional video fallback | 12 original SVGs; zero unverified videos; synthetic importer video mapping test | PASS |
| No protected bank data | token scan + checkpoint projection | PASS |
| Single catalog source | `catalog.cjs` loader test | PASS |
| No schema/rules/index change | content/media/test/doc updates only | PASS |

---

## 10. Not done / remaining risks

- **Import, upload, publish, and rollback are N3-04.** The tree is not yet in
  Firestore; fixtures still seed placeholder sections until N3-04.
- **AI source sections are N3-05.** They are intentionally absent here.
- **Flutter rendering is N3-06.** The client must render Markdown safely and
  show `fallback` on video error.
- **Zero external videos are published.** No verified source/license/transcript
  was available, `ffmpeg` is absent, and the Flutter lesson reader renders only
  fallback text for video sections. A genuine video needs verified licensing,
  source metadata, transcript/captions, and player support before publication.
- Arabic content (including the new Arabic diagram alt/caption strings) is
  authored but still requires native-speaker review; N3-07 remains the review
  gate.
- Physical Android rendering of the updated SVG diagrams was not re-verified
  in this task; Flutter analyzer/widget tests are the executed evidence.
- No deployment, commit, or push was performed; the tree is Git-ready but
  uncommitted.
