# HANDOFF.md

**Project:** Networking Fundamentals Learning Mobile Application - graduation MVP
**Handoff date:** 2026-11-18 (Revision 15)
**Revision:** 16 - N3-07 complete: course-01 (Networking Fundamentals) content reviewed and improved (lesson-01-01 and lesson-01-02 expanded with bilingual teaching-quality sections, LAN/WAN, topology comparison, key terms), staged as v004, published, verified on RKGYC042G6T lesson reader, and AI export run (24 sections). `flutter analyze` 0 issues, `flutter test` 44/44, backend regression 273/273 + fixtures:verify 17/17. N3 step complete.
**Last completed task:** N3-07 - content review and first-course end-to-end teaching quality (course-01 content improved, staged/published as v004, verified on device, AI export 24 sections)
**Current phase:** Step 5 = **N3 Approved content and catalog** - COMPLETE (N3-01..N3-07 done)

---

## 1. PROJECT & GOAL

**What it is:** Android learning app (graduation project, 2 developers) teaching networking fundamentals through **6 sequential bilingual (Arabic/English) courses**, with checkpoints, backend-authoritative timed quizzes, sequential course unlocking, a **fully local** AI tutor (no external AI provider), and an offline IPv4/VLSM subnet calculator.

**Stack:**
- Flutter + Riverpod (Android, API 26+) - Developer B
- Firebase Auth / Firestore / Functions **Emulators** -> TypeScript backend - Developer A (the user)
- Local Python/FastAPI AI service (zero-cost, CPU-only, localhost)
- Windows 10 laptop; demo over laptop-hosted LAN; no paid services

**Roadmap:** **N1-N7 is the active plan.** P0-P9 is archive only; N0 is closed.

**Progress:**
- **Step 3 = N1 Standardized API Contracts - COMPLETE** (N1-06...N1-12; N1-10 rules-level ownership closed by N2-04/N2-05, runtime ownership remains N4/N5).
- **Step 4 = N2 Data model & security rules - COMPLETE**
  - N2-01 Firestore schema - complete (docs only)
  - N2-02 IDs / invariants / ownership / index plan - complete (docs only)
  - N2-03 emulator fixtures - complete and verified
  - N2-04 least-privilege `firestore.rules` - complete and verified
  - N2-05 positive/negative/ownership-attack rule suite - complete and verified
  - N2-06 indexes/migrations - complete and verified (11 composite indexes)
  - N2-07 deletion & content-version lifecycle checks - complete and verified
- **Step 5 = N3 Approved content and catalog - IN PROGRESS**
  - N3-01 locked course catalog (6 courses, 12 bilingual lesson contracts) - complete and verified
  - N3-02 approved-content read path (D-09 direct SDK reads) - complete and verified; contract in `content-read-n3.md`
  - N3-03 Git-managed bilingual content (22-file tree + 19-test validator) - complete and verified; contract in `content-n3.md`
  - N3 addendum (not in the original N1-N7 list): `POST /profile` provisioning - complete and verified end to end; contract in `api-contract.md` 5.5. The backend creates `users/{uid}` with the Admin SDK (N2-04 keeps `allow create: false`), idempotently, and the Flutter client calls it after registration.
  - N3 addendum 2 (2026-11-18): `POST /deleteAccount` - complete and verified end to end; contract in `api-contract.md` 5.6 and `openapi.yaml`. `functions/src/delete-account.ts` executes the `data-model.md` section 7 purge order in one request (tombstone + profile `status = "deleted"` in one transaction, Auth deletion, 5-subcollection recursive purge, profile removal, tombstone -> `purged`), resuming after a partial failure and failing closed (`403 FORBIDDEN`) on an already-`purged` tombstone. `ensureProfile` now enforces the **V-20 tombstone guard** so a stale token cannot resurrect a deleted or purged profile. New error code `DELETION_UNAVAILABLE` (503).
  - Windows reproducibility: `.gitattributes` pins LF for `backend/**`, because `content.n3` (byte checks) and `eslint-config-google` (`linebreak-style`) both reject CRLF on a default `core.autocrlf=true` clone. Verified green: content.n3 19/19, catalog 11/11, lint clean.
  - N3-06 Flutter catalog + course detail + lesson reader - complete and verified on the physical device (commits `62572fc`, `1cdcf6c`):
- N3-07 content review and first-course end-to-end teaching quality - complete and verified:
  - course-01 (Networking Fundamentals) lessons reviewed and expanded: lesson-01-01 now defines network/node/link/LAN/WAN with examples and key terms (4 sections); lesson-01-02 now compares star/bus/ring/mesh with pros/cons and selection guidance (4 sections). Bilingual EN/AR maintained; checkpoints unchanged.
  - `content.n3.test.mjs` 19/19 and `catalog.test.cjs` 11/11 after edits.
  - Staged as `v004` (391 documents, checksum `d996be32…89b51`), published; pointer now `v004`.
  - AI export run on v004: 24 sections, checksum `967aa007…97b48`, 1 batch.
  - Device verified on RKGYC042G6T: course detail showed "15 min read" for both lessons; lesson reader rendered the new expanded sections; no Flutter exceptions/overflows.
  - Fixtures reseeded afterwards (pointer restored to v001, 424 docs, verify 17/17).
    - new `mobile/lib/features/content/`: D-09 read models and `ContentRepository` (pointer -> published version doc -> ordered children; `formatVersion == 1`, stale-item guard, six-course cap, fail-closed locks, `CONTENT_LOCKED`/`CONTENT_OFFLINE`/`CONTENT_UNAVAILABLE`, per-version in-memory cache)
    - catalog keeps its visual design but shows real titles and Open/Locked from `users/{uid}/courseProgress`; loading, retry and empty states added
    - course detail lists real lessons; lesson reader renders ordered text/image/video sections, checkpoint question/options (answer key stays server-side), Arabic/RTL through the existing `MyApp.changeLanguage`, and a cached offline read
    - known gaps left untouched at N3-06 time: the mock `LearningPathScreen` opened the real catalog; the guest buttons in Welcome and the catalog promo card are still no-ops. **Closed by the 2026-11-18 gap-fix pass:** `login_screen.dart` now performs a real `FirebaseAuth` sign-in (form validation + provision + `pushReplacement(LearningPathScreen)`), `sign_out_screen.dart` calls `signOut()`, `delete_account_screen.dart` runs the full delete flow, the Learn nav item is wired, and the quiz screens route the AI Tutor item to the focus-mode screen.
  - N3-04 validated importer/publish/rollback - complete and verified; contract in `content-import-n3.md`:
    - `functions/scripts/content-import.cjs` validates the public tree + server-only CSV sources before any write (6 courses, 12 lessons, 18 quizzes, 324 questions, 12 checkpoint keys, 391 documents), maps `asset` -> `imageUrl` (verified SVG bytes in `functions/.local/content-assets`) and `videoId` -> `videoUrl`, and writes banks/checkpoint keys only to server-only paths
    - `import-content.cjs` CLI: `validate`, `stage`, `preview`, `publish`, `rollback`; publish/rollback are single Admin SDK transactions and never rewrite content
    - `backend/tests/content-import.n3.test.mjs` 14/14 in namespace `demo-networking-contentimport`: missing fields, duplicate IDs, broken references, insufficient bank size, missing private key, client-side answer leak, asset/video mapping, staging invisibility under the real rules, atomic publish, failed publish with unchanged pointer, rollback, failed rollback with unchanged pointer
    - device verified on `RKGYC042G6T` with CLI-published `v004`: course detail showed `15 min read` (new v004 data, not cached v001 fixtures) and the lesson reader showed the real section text/alt/caption and checkpoint after rebuilding with `FIREBASE_EMULATOR_HOST=192.168.1.4`; CLI rollback restored `v001`, fixtures were reseeded afterwards
  - Stabilization gate (2026-11-18) - VERIFIED: `flutter analyze` 0 issues (85 deprecated `withOpacity` calls migrated to `withValues`, 9 unused imports and 5 unused helpers removed); the default counter widget test was replaced with a real `ProviderScope(child: MyApp())` welcome-screen/locale smoke test; `welcome_screen.dart` is now scrollable so small surfaces no longer overflow; `api-contract.test.cjs` knows the two profile-addendum error codes; fixture verification checks the 4 seeded profiles instead of requiring the `users` collection to contain only seeded accounts. Rebuilt and reinstalled on `RKGYC042G6T`; logcat showed no Flutter overflow/exception and the UI hierarchy contained the full welcome screen.
  - Test pass (2026-11-18, current) - VERIFIED: `flutter analyze` 0 issues, `flutter test` **44/44** (api_client 7, content_models 11, quiz_flow 7, screens 8, subnet_calculator 5, welcome_flow 5, widget_test 1). Two root-cause bugs were found by the earlier tests and fixed - `subnet_calculator_screen.dart` stripped a user-typed `/` from the prefix before rendering `Network address` (was rendering `addr//26`), and `quiz_screen.dart` used `'0${index+1} / 10'` (rendered `010 / 10`) now `padLeft(2, '0')`. Backend: build + lint clean, **16 files 273/273** (fixtures 19, catalog 11, authorization 16, api-contract 7+5, delete-account 9+3, ai-export 9, content 19, content-import 14, content-read 34, firestore rules 91+4, indexes 20, lifecycle 23, auth 6, health 5, profile 8) plus `fixtures:verify` 17/17 and `import-content validate` exit 0.
  - Device sweep (2026-11-18, `RKGYC042G6T`, APK built with `FIREBASE_EMULATOR_HOST=192.168.1.4`) - VERIFIED: welcome (no overflow), sign-in, guest catalog (6 courses, 4 locked as guest, RTL mirror + Arabic titles), course detail, lesson reader (fixture content, checkpoint -> quiz), full quiz `07/10` -> `08/10` -> jump to `10/10` -> submission -> result `80%`, registration empty-field validation (4 messages, no Auth call), subnet calculator recalc `10.20.30.0/24` (256/254/binary), AI tutor General/This-course tab switch, profile -> sign-out confirm -> delete-account screen, and a real registration end to end: `device.test01@example.test` created in Auth (displayName `Device Tester`) and `users/{uid}` provisioned (`role: student`, `status: active`). At this point the sign-in, sign-out and delete buttons were still design-stage no-ops; the five gaps it exposed are listed below and were closed afterwards. Final logcat scan: no Flutter exceptions/overflows.
  - Gap-fix pass (2026-11-18, `RKGYC042G6T`, APK built with `FIREBASE_EMULATOR_HOST=192.168.1.4`) - VERIFIED on the device after the five gaps were closed:
    - **Gap 1 sign-in:** empty submit showed `Please enter your email.` / `Please enter your password.`; a wrong credential showed the red `Incorrect email or password.` SnackBar; a real `device.test02@example.test` sign-in navigated to `Your learning path` (`uid mr0SXZoPg0GEPlU3Qq2RyGdiwiyz`). Registration of the same account earlier provisioned `users/{uid}` through `POST /profile`.
    - **Gap 2 sign-out:** Profile -> Sign out -> Confirm returned to the welcome screen; the local session is cleared.
    - **Gap 3 delete account:** all three client validations showed their SnackBars in order (`Enter your password to continue.` -> `Type DELETE to confirm.` -> `Please confirm that you understand this is permanent.`); after password + `DELETE` + checkbox the real deletion ran and returned to welcome. Backend evidence: Auth `recordsCount` 69 -> 68, `users/{uid}` -> 404, all five private subcollections empty (`courseProgress`, `lessonProgress`, `attempts`, `quizState`, `idempotency`), and `accountTombstones/{uid}` -> `status: purged`, `reason: userRequest`, `lastKnownRole: student`, a fresh `requestId` UUID and `purgeAfter` = now + 30 days. Sign-in with the deleted account now returns 400.
    - **Gap 4 Learn nav:** Profile -> Learn navigated back to `Your learning path`.
    - **Gap 5 quiz focus mode:** on `QuizScreen` and `QuizSubmissionScreen` the AI Tutor item opened `AiTutorQuizRestrictionScreen` (`Focus mode is on`, `Return to my quiz`); on `QuizResultScreen` (after `Submit quiz`) the same item opened the normal tutor (`General chat`).
    - Final logcat scan: no Flutter exceptions, no `RenderFlex overflow`, no app errors.
  - Backend deletion coverage (2026-11-18): `backend/tests/delete-account.http.test.mjs` **9/9** (method 405 + `Allow: POST`, missing/invalid token, `no-store`, full purge order, repeat-after-purge, stale token, client tombstone write denied, live-token tombstone guard) and `backend/functions/tests/delete-account.test.cjs` **3/3** (full purge, resume after a partial failure, fail-closed `FORBIDDEN`). `profile.http.test.mjs` 8/8 and `api-contract.test.cjs` 7/7 after the V-20 guard. The Auth emulator rejects tokens of deleted users, so HTTP repeat/stale-token tests assert 401; the `FORBIDDEN` branch is covered by the direct unit test.
  - Known gaps found while testing - **all five now closed** (see the gap-fix pass above). Remaining non-gaps, left as-is by design: the Welcome and catalog-promo guest buttons are no-ops, and the Profile/sign-out/delete screens still render static demo identity strings (`Sara Ahmed`) rather than the signed-in user's real profile.
  - N3-05 AI knowledge exporter - complete and verified; contract in `backend/docs/ai-export-n3.md`:
    - `functions/scripts/ai-export.cjs` resolves the active pointer (or an explicit published `--version`), reads path-scoped courses/lessons with the Admin SDK, and builds one EN + one AR section per approved lesson under `contentVersions/{version}/aiSections/**`. It ignores `quizId`/`checkpoint`, never reads `quizBanks/**` or checkpoint keys, rejects answer-key/explanation fields, strips Markdown, hashes each section, and fails closed on any V-11 violation.
    - `functions/scripts/export-ai.cjs` CLI: `validate` (read-only), `export` (idempotent batches), `preview` (metadata only). CLI verified in namespace `demo-networking-aiexport-cli`: 1 course / 1 lesson / 2 sections, checksum `dab859ab...9678e41`, orders 1 and 2, `written: 2`, `batches: 1`.
    - `backend/tests/ai-export.n3.test.mjs` 9/9 in namespace `demo-networking-aiexport`: bilingual shape, ID grammar, no assessment tokens, plain text, deterministic checksum, unapproved/leak fail-closed, pinned server-only writes, idempotence, client denial under real rules with D-09 lesson read unchanged, and non-published fail-closed.
- **Confirmed N3 queue (from the N1-N7 roadmap):** N3-01 catalog (done) -> N3-02 content read path (done) -> N3-03 Git-managed bilingual content (done) -> N3-04 validated importer/publish/rollback (done) -> N3-05 AI knowledge exporter (done) -> N3-06 Flutter catalog/lesson reader (done) -> N3-07 content review and first course end-to-end (done). **N3 step complete.**

---

## 2. WORKING ENVIRONMENT

**Paths (authoritative):**
- GitHub clone under active work: `E:\Graduation_Project2_GitHub` (branch `main`, remote `damam881-blip/Graduation_Project2`)
- Legacy local copy (do not edit): `E:\Graduation_Project2` - **no `.git` anywhere**
- Repo: `E:\Graduation_Project2_GitHub\networking-fundamentals`
  - Firebase root: `...\backend`
  - Functions package (build/lint run here): `...\backend\functions`
  - Backend tests: `...\backend\tests`; Functions tests: `...\backend\functions\tests`
  - Docs: `...\backend\docs`
  - Fixture scripts: `...\backend\functions\scripts`
  - Flutter: `...\mobile`; AI service: `...\ai_service` (+ `.venv\Scripts\python.exe`)
- Do not touch: `E:\Graduation_Project2\flutter_device_test`
- Source docs: `E:\Network Project\Keep Up` (MVP handoff MD/DOCX, Phase 1 Signoff DOCX), previous handoff MD
- Scratch/evidence (outside repo): `C:\Users\HP\AppData\Local\Temp\opencode\`

**Toolchain:** Windows 10 x64, PowerShell; Node **24.15.0**, npm **11.12.1**, Firebase CLI **15.34.2**. Historical, not re-verified: Flutter 3.47.9 / Dart 3.13.7, Python 3.12.10.

**Emulators:** project **`demo-networking-p1`** - Auth **9099**, Firestore **8080**, Functions **5001** (base `http://127.0.0.1:5001/demo-networking-p1/us-central1`). They may not survive a session restart; emulator data is lost on restart and must be reseeded.

`backend/firebase.json` binds auth/firestore/functions to `0.0.0.0` so a physical device can reach them over Wi-Fi, and `backend/.firebaserc` pins the project (an empty one starts `demo-no-project` and breaks Auth). `emulators:start --host` no longer exists in CLI 15; details and verification commands in `backend/docs/emulator-local.md`.

Three test suites use **separate** Firestore namespaces and never touch the seeded fixtures: `demo-networking-rules` (N2-05 rules), `demo-networking-indexes` (N2-06 index query shapes), and `demo-networking-lifecycle` (N2-07 publish/rollback + account purge). Each clears only its own namespace.

```powershell
Get-NetTCPConnection -LocalPort 9099,8080,5001 -State Listen -ErrorAction SilentlyContinue | Select-Object LocalPort
cd E:\Graduation_Project2_GitHub\networking-fundamentals\backend
firebase emulators:start --only auth,firestore,functions --project demo-networking-p1
```
Expected: `All emulators ready!` and `Loaded functions definitions from source: health, me, profile, deleteAccount, studentAccess, adminAccess`.

---

## 3. WHAT HAS BEEN DONE SO FAR

### 3.1 Gate + N1 (previous session, condensed)

| Task | Deliverable |
|---|---|
| Gate | Tree matches RAR snapshot; 31/31 tests; disabled Admin -> 401 `INVALID_TOKEN` |
| N1-06 | `backend\functions\src\api-response.ts` - v1 envelope helpers |
| N1-07 | `backend\functions\src\api-errors.ts` - error catalog (5 codes at N1; 8 now: `+ METHOD_NOT_SUPPORTED`, `PROFILE_UNAVAILABLE` after the profile addendum, `+ DELETION_UNAVAILABLE` after the deletion addendum), byte-identical messages |
| N1-08 | `backend\functions\src\index.ts` - all 4 endpoints use helpers; 17 observations byte-identical |
| N1-09 | `backend\functions\tests\api-contract.test.cjs`, `backend\tests\api-contract.http.test.mjs` - 7 + 5 tests |
| N1-11 | `backend\docs\api-contract.md`, `backend\docs\openapi.yaml` (validates: 6 paths, 8 codes; the profile/deletion addenda brought the spec in line with the contract doc) |
| N1-12 | `backend\docs\security-review-n1.md` - F-01...F-09 findings |

### 3.2 N2-01 - Firestore schema (documentation only)

- **Created:** `backend\docs\data-model.md` (~796 lines, 16 sections, 28 tables).
- Covers: Firestore-native principles, collection tree, versioned content (`contentVersions/{v}` pointer at `system/publishedContentVersion`), user collections (`courseProgress`, `lessonProgress`, `attempts`, `quizState`, `idempotency`), tombstones, `adminAudit`, atomic publish/rollback, index plan, trust matrix, ownership summary.
- section 14 records the eight confirmed decisions (D-01...D-08).
- No code, rules, or index changes.

### 3.3 N2-02 - IDs, invariants, ownership, index plan (documentation only)

- **Created:** `backend\docs\schema-lock.md` (~281 lines, 9 sections).
- 12 ID grammars, invariants **V-01...V-20**, timestamp/ordering policy, per-collection ownership predicates (**section 5** -> N2-04), staged index plan (**section 6** -> N2-06), fixture matrix (**section 7** -> N2-03).
- No code, rules, or index changes.

### 3.4 N2-03 - Emulator fixtures (verified)

- **Created:**
  - `backend\functions\scripts\fixtures.cjs` - model builder + seed + verify (~1,870 lines)
  - `backend\functions\scripts\seed-emulator.cjs`, `verify-fixtures.cjs` - runners
  - `backend\functions\tests\fixtures.test.cjs` - 19-test node:test suite
  - `backend\docs\fixtures-n2.md` - runbook (accounts, reset scope, time sensitivity)
- **Modified:** `backend\functions\package.json` (`fixtures:seed`, `fixtures:verify`, `fixtures:test`); `backend\firebase.json` (exclude `functions\scripts` from deploy packaging).
- Seeds **424 documents** + 5 Auth records (4 live, 1 deleted). Fixture-owned reset only.
- Uses the Admin SDK (bypasses rules); `firebase-admin` v14 subpath imports (`/app`, `/firestore`, `/auth`); sets `NO_GCE_CHECK=true` to silence emulator metadata warnings.

**Seeded counts:** 383 content docs (6 courses, 12 lessons, 18 quizzes, 18 banks, 288 questions, 24 AI sections, 12 private checkpoint keys), 4 profiles, 7 courseProgress, 5 lessonProgress, 12 attempts (8 finalized / 1 expired / 1 void / 2 active), 9 quizState, 1 idempotency, 1 tombstone, 2 audit events.

**Fixture accounts (emulator-only password `FixturePass123!`):**

| UID | Role | State | Purpose |
|---|---|---|---|
| `fixture-student-01` | student | active | 01-02 completed, 03 in progress, 04-06 locked |
| `fixture-student-02` | student | active | 3 failures -> active 30-min cooldown |
| `fixture-admin` | admin | active | audit actor |
| `fixture-disabled` | student | disabled | disabled account |
| `fixture-deleted` | - | deleted | tombstone only |
| guest | - | no account | unauthenticated |

**Commands run and results:**

```
cd ...\backend\functions
npm run fixtures:seed     -> totalDocuments 424
npm run fixtures:verify   -> checks 17, pass 17, fail 0
npm run fixtures:test     -> tests 19, pass 19, fail 0
npm run build             -> tsc clean
npm run lint              -> eslint clean
cd .. && node --test <six files>  -> tests 43, pass 43, fail 0
```

### 3.5 N2-04 - Least-privilege Firestore rules (verified)

- **Modified:** `backend\firestore.rules` - 9-line deny-all -> **140 lines / 17 match blocks**.
- **Created:** `backend\docs\rules-n2.md` - policy map, design notes, evidence, limitations.
- **Policy implemented:**
  - `system/publishedContentVersion`: public read, no write.
  - `contentVersions/{v}` and course metadata: read only when `v` is the active pointer (staging/archived hidden).
  - Lessons/quizzes: `course-01` free, later courses require own `courseProgress` with `status != "locked"`; missing progress denies.
  - `private/**` (checkpoint keys), `quizBanks/**`, `aiSections/**`: server-only.
  - `users/{uid}`: own read; update only `displayName` / `preferredLanguage`, only while `status == "active"`; role/status/email/uid/timestamps immutable.
  - `courseProgress` / `lessonProgress`: own read only.
  - `attempts`, `quizState`, `idempotency`, `accountTombstones`, `adminAudit`: server-only.
  - Default deny for everything else. Functions use the Admin SDK and bypass rules.
- **Evidence:** temporary 50-assertion probe (deleted) -> **50/50**; fixtures 19/19; legacy 43/43; verify 17/17. Only `firestore.rules` differs from the N2-03 baseline (10/11 protected files unchanged).
- **Confirmed behavior:** quiz **lists** must filter by `courseId` (`where("courseId","==",...)`); unconstrained quiz lists cannot evaluate `resource.data.courseId` and fail closed. Index I-01 covers the query shape.

### 3.6 N2-05 - Durable rules suite (verified)

- **Created:** `backend\tests\firestore.rules.n2.test.mjs` - 954 lines, **91 tests**.
- **Updated:** `backend\docs\rules-n2.md` - suite evidence + list-query limitation.
- Runs in `demo-networking-rules` and calls `clearFirestore()` there, so fixtures are untouched.
- Covers: guest active-content surface; staging/archived denial; locked courses; checkpoint keys, banks, questions, AI sections; guest writes; owner profile read/update; role/status/email/uid/timestamp/field/length/language escalation; cross-user profile and progress; attempts/quizState/idempotency; disabled owner; admin client denials; content read-only; collection-group and default-deny attacks.
- **Isolation evidence:** `fixtures:verify` 17/17 -> rules suite 91/91 -> `fixtures:verify` 17/17.
- No rules, source, or existing-test changes.

### 3.7 N2-06 - Indexes and migration policy (verified)

- **Modified:** `backend\firestore.indexes.json` - empty scaffold -> **11 composite indexes** (I-01...I-11) in staged order: content (I-01, I-02, I-08) -> progress (I-06) -> attempts/quiz (I-03, I-04, I-05) -> admin/audit (I-07, I-09, I-10, I-11). Strict JSON, empty `fieldOverrides`.
- **Created:** `backend\tests\indexes.n2.test.mjs` - 554 lines, **20 tests**; `backend\docs\indexes-n2.md` - index->query map, TTL policy, migration policy, risks.
- **I-12** (`quizState.cooldownUntil`) is single-field: the automatic index covers it, so no composite entry is added; the suite asserts its absence and exercises the cooldown sweep.
- **I-01 clarification:** the list query is lesson quizzes only (`type == "lesson"`); the final quiz is a direct read via `courses/{c}.finalQuizId`, which is why `type` is an equality field.
- **Verification model:** the emulator does not enforce composite indexes, so the suite has two layers - (a) static: the file must match the canonical plan exactly, in order, with no extras/duplicates; (b) live: every documented query runs against seeded data in `demo-networking-indexes` and asserts the exact ordered result set.
- **Mutation check:** flipping `deletedAt` to DESCENDING made the suite fail (exit 1, exact diff); the file was restored byte-for-byte and returned to 20/20.
- **Evidence:** index suite 20/20; combined 8-file **154/154** at the N2-06 gate (177/177 after N2-07); fixtures 17/17 before and after the suite; build/lint clean.
- **Not done by design:** no deploy (no live project); TTL is documented only; no schema migration script is needed (Firestore is schemaless; versioned content is the migration path).

### 3.8 N2-07 - Deletion and content-version lifecycle (verified)

- **Created:** `backend\tests\lifecycle.n2.test.mjs` - **23 tests**; `backend\docs\lifecycle-n2.md` - sequences, scope limits, evidence, risks.
- **No production file changed:** rules, Functions source, indexes, and existing tests are untouched.
- **Account sequence verified in order:** tombstone (`status = "deleted"`) -> profile `status = "deleted"` -> Auth deletion -> five private subcollections purged -> profile removed -> tombstone `status = "purged"` and retained. Intermediate states are asserted, so the order cannot silently change.
- **Deletion evidence:** A real Auth emulator user is created and deleted; sign-in fails afterwards. The owner can read its own deleted profile but cannot update it. Guests, students, and an `admin`-claim client cannot read, list, create, update, or delete tombstones. Clients cannot recreate the profile or progress for the purged UID. A live account is untouched.
- **Content sequence verified:** staging, archived, and rolledBack versions are invisible to clients; active content is readable. Publish flips pointer + version statuses in one transaction; a failed transaction leaves the pointer unchanged; rollback restores the previous version and hides the bad one while the Admin path can still read it for pinned attempts.
- **Retention:** executable reference policy (active + two most recent historical versions + versions pinned by active attempts; staging is purgeable). Pins are derived from a real collection-group query over active attempts.
- **Mutation check:** widening the version read rule to `if true` produced 3 failures (staging, archived/rolledBack, post-publish visibility); rules were restored by hash and the suite returned to 23/23.
- **Evidence:** lifecycle suite 23/23; combined 9-file **177/177**; fixtures 17/17 before and after; build/lint clean.
- **Deferred, not claimed:** automated retention/purge job, TTL, deployment. **V-20 is no longer deferred:** `ensureProfile` enforces the tombstone guard (`403 FORBIDDEN` for any UID with a tombstone), added by the 2026-11-18 deletion addendum; the remaining mutation endpoints (N4/N5) must still get the guard.

### 3.9 N3-01 - Locked course catalog (verified)

- **Created:** `backend\functions\scripts\catalog.cjs` - single source for 6 course IDs/order/titles/descriptions and 12 lesson contracts (title + summary, EN/AR).
- **Created:** `backend\functions\tests\catalog.test.cjs` - **11 tests** (IDs/order, FR-05 endpoints, bilingual fields, >=12 lessons, no quiz data, UTF-8 no BOM).
- **Created:** `backend\docs\catalog-n3.md` - before/after, course and lesson tables, contract rules, acceptance criteria.
- **Modified:** `backend\functions\scripts\fixtures.cjs` - imports the catalog (inline arrays removed); course descriptions and `estimatedMinutes` now come from it.
- **Modified:** `backend\functions\package.json` - adds `catalog:test`.
- **Decisions recorded:** D-09 content reads use the direct Firestore SDK (no Functions read endpoints in N3); D-10 catalog IDs/order/names locked.
- **Names:** `course-01` "Networking Fundamentals" ... `course-06` "Network Security Basics" (FR-05 endpoints). Arabic names live in the catalog and `catalog-n3.md`.
- **Unchanged:** 6 courses / 12 lessons / 424 documents; rules, indexes, Functions source, existing tests.
- **Evidence:** catalog 11/11; fixtures 19/19; seed 424; verify 17/17; full regression 177/177; build/lint clean.
- **Not content-complete:** lesson bodies and media remain fixtures until N3-03/N3-07.

### 3.10 N3-02 - Approved-content read path (verified)

- **Created:** `backend\tests\content-read.n3.test.mjs` - **34 tests** in `demo-networking-contentread`, using the real `firestore.rules`.
- **Created:** `backend\docs\content-read-n3.md` - read sequence, query/index map, versioned result contract, guest/locked matrix, error handling, acceptance criteria.
- **Modified:** `backend\docs\api-contract.md` section 8 - links the exact read contract and clarifies path-scoped lesson lists.
- **Design (D-09):** direct Firestore SDK reads; no Functions `getCourses`/`getLessons` endpoints. The roadmap's "confirmed alternative" is recorded explicitly.
- **Proven:** pointer/version resolution; six-course catalog; course-01 lessons/quizzes; final quiz via `finalQuizId`; guest and no-progress denial for course-02; unlocked course-02 success; locked course-03 denial; banks/AI/private/write denial; unconstrained quiz lists and collection-group lesson queries fail closed; missing pointer denies all content; non-active version paths denied.
- **Nuance recorded:** lesson lists are path-scoped (no `courseId` filter needed); quiz lists are top-level and **must** filter by `courseId`.
- **Unchanged:** schema, `firestore.rules`, `firestore.indexes.json`, Functions source, existing tests.
- **Evidence:** content-read 34/34; fixtures 17/17 before and after; full regression **211/211**; build/lint clean.

### 3.11 N3-03 - Git-managed bilingual content (verified)

- **Created:** `backend\content\` - **22 files**: `manifest.json`, `catalog.json`, 6 course files, 12 lesson files, 2 SVGs, `README.md`.
- **Created:** `backend\tests\content.n3.test.mjs` - **19 tests** (no emulator): manifest/version, no orphans, UTF-8/no-BOM/LF, course/lesson schema, section IDs/types/order, text and one-media rule, image existence and SVG shape, video ID/fallback, public-only checkpoint, protected-token scan, catalog agreement, ID uniqueness/grammar, bilingual completeness, size caps, `catalog.cjs` loader.
- **Created:** `backend\docs\content-n3.md` - before/after, tiers, schema, media policy, source-to-Firestore mapping, versioning, evidence, acceptance, risks.
- **Created:** `backend\content\README.md` - layout, content tiers, authoring rules, mapping, validation, versioning.
- **Modified:** `backend\functions\scripts\catalog.cjs` - now loads `../../content/catalog.json` and maps `{en,ar}` to `[en,ar]`; remains the single catalog source used by fixtures and `catalog:test`.
- **Content:** `v003`, `formatVersion: 1`, EN/AR on every user-visible string; 12 authored lessons (3 sections each), 1 image lesson + 1 video lesson (placeholder ID exercises FR-08 fallback); checkpoint question/options only, never an answer.
- **Protected-data boundary:** the validator scans every JSON file for `correctOptionId(s)`, `explanation`, `quizBank`, `checkpointKey`, `answerKey`, `review`, and a `"questions"` array; any match fails. Banks/keys are imported server-only by N3-04.
- **Unchanged:** schema, `firestore.rules`, `firestore.indexes.json`, Functions TS source, existing tests; fixture counts remain 6/12/424.
- **Evidence:** content 19/19; catalog 11/11; fixtures 19/19 and 17/17; seed 424; full regression **230/230**; build/lint clean.

### 3.12 Documentation set

`backend\docs\{data-model.md, schema-lock.md, catalog-n3.md, content-read-n3.md, content-n3.md, fixtures-n2.md, rules-n2.md, indexes-n2.md, lifecycle-n2.md, api-contract.md, openapi.yaml, security-review-n1.md}` - links and Markdown tables validated.

---

## 4. KEY DECISIONS & RULES

**Source of truth**
1. Current source/tests > Phase 1 Signoff > handoff narrative.
2. Never mark a task complete without build + lint + tests + acceptance evidence.
3. N1-N7 is the execution order; P0-P9 is archive.
4. Unresolved scope conflict: Phase 1 Signoff lists Google Sign-In, Admin Web Panel, local notifications, encrypted 7-day SQLite chat, Crashlytics; the superseding Final Implementation Specification was never uploaded. Do not silently choose; does not affect N1/N2.

**Contract decisions**
5. v1 envelope has **no `schemaVersion` / correlation ID**; adding either is breaking.
6. Error catalog holds only the 5 emitted codes.
7. `403` = role mismatch/disabled/user-not-found; `401` = token failure; `503` = Auth lookup failure.
8. Roles are strict, not hierarchical.
9. Client branches on `error.code`, never message text.

**N2 schema decisions (D-01...D-08, normative in `data-model.md` section 14)**
- D-01 `attempts`, `quizState`, `idempotency` are **server-only**; Flutter uses API only.
- D-02 unlock check reads `get(courseProgress)`; no `entitlements` collection.
- D-03 checkpoint explanation released only after a correct submission.
- D-04 attempts retained for MVP; last 3 content versions retained.
- D-05 `users.role` is a mirror only; **Auth custom claims are authoritative**.
- D-06 `adminAudit` is server-only and append-only.
- D-07 lesson complete = `checkpointPassed && lessonQuizPassed`.
- D-08 cooldown is per quiz.

**N3 content decisions (D-09...D-10, normative in `data-model.md` section 14)**
- D-09 approved content is read by the Flutter client through the **Firebase client SDK** under the N2-04 rules; N3 adds no Functions read endpoints.
- D-10 catalog IDs, order, and EN/AR names are locked in `scripts\catalog.cjs`; see `catalog-n3.md`.

**Content read conventions (N3-01/D-09)**
- Do not add course/lesson/quiz Functions read endpoints unless a new decision supersedes D-09.
- Guests see all course metadata and `course-01` lessons/quizzes; later courses require own `courseProgress.status != "locked"`.
- Quiz lists must filter by `courseId`; unconstrained lists fail closed by design. Lesson lists are path-scoped, so no filter is needed; collection-group lesson queries fail closed.
- `scripts\catalog.cjs` is the only catalog source; it loads `backend\content\catalog.json`. `catalog:test` must pass after any title or lesson change.
- Run `content-read.n3.test.mjs` after any rules or read-sequence change; it uses `demo-networking-contentread`, never the fixture namespace.
- Run `content.n3.test.mjs` after any content edit; it validates bytes, IDs, references, bilingual pairs, media, and the protected-token boundary without an emulator.
- Public content lives only in `backend\content`; quiz banks, answer keys, explanations, and checkpoint keys must never be added there. Add them through the server-only N3-04 path instead.

**Rules conventions (N2-04/N2-05)**
- Rules never use `users.role` as a grant; they identify the caller by token UID.
- Only owner-writable profile fields: `displayName`, `preferredLanguage`, while active.
- Quiz lists require a `courseId` filter; do not "fix" the fail-closed behavior by widening rules.
- A collector-level `get()` costs one read per evaluated document; acceptable at MVP scale.
- Do not weaken the Functions (Admin SDK) path.

**Index conventions (N2-06)**
- Every composite entry must map to a documented query shape and be exercised by `backend\tests\indexes.n2.test.mjs`; no speculative indexes.
- Equality fields first, then the `orderBy` field; directions must match the query exactly.
- `quizState.cooldownUntil` is single-field -> rely on the automatic index; do not add a composite duplicate.
- `I-01` requires the `type == "lesson"` equality; a query that orders only by `order` needs `(courseId, order)` instead.
- TTL policies and deployments are out of `firestore.indexes.json`; do not claim them as done.
- Run index tests in `demo-networking-indexes`; never seed/clear a fixture namespace from them.

**Lifecycle conventions (N2-07)**
- Deletion order is fixed: tombstone -> profile `status = "deleted"` -> Auth -> private subcollections -> profile document -> tombstone `status = "purged"`. The tombstone is never deleted.
- The tombstone is server-only; no client read or write. A purged UID must not be resurrected.
- Publish/rollback are single transactions that flip the pointer and the two version statuses; content documents are never rewritten.
- Retention: active + two most recent historical versions + any version pinned by an active attempt; staging imports are purgeable.
- V-20 (tombstone guard): **enforced in `ensureProfile`** since the deletion addendum (a UID with a tombstone gets `403 FORBIDDEN`). Every remaining user-data mutation endpoint (N4/N5) must add the same guard inside its transaction before it is claimed enforced.
- Run lifecycle tests in `demo-networking-lifecycle`; they may create/delete their own Auth user but must not touch fixture accounts.

**Must not change unless a task explicitly requires it (11 files)**
`backend\functions\src\index.ts`, `auth.ts`, `authorization.ts`, `backend\firestore.rules`, `backend\firestore.indexes.json`, `backend\functions\tests\api-contract.test.cjs`, `backend\tests\api-contract.http.test.mjs`, `auth.http.test.mjs`, `health.http.test.mjs`, `firestore.rules.test.mjs`, `backend\functions\tests\authorization.http.test.cjs`.
**History:** N2-04 changed `firestore.rules`; N2-05, N2-06, and N2-07 added new test files without editing existing tests; N2-06 changed `firestore.indexes.json`. Rules, Functions source, and existing tests remain untouched by N2-07. N3-01 changed only `scripts\fixtures.cjs` (catalog import) and added `scripts\catalog.cjs`, `tests\catalog.test.cjs`, and the `catalog:test` script. N3-02 added `tests\content-read.n3.test.mjs` and docs only. N3-03 added `backend\content\**`, `tests\content.n3.test.mjs`, `docs\content-n3.md`, and rewrote `scripts\catalog.cjs` as a loader over `content\catalog.json`; no protected file changed.

**Engineering rules**
- One logical task at a time; no skipping, no duplicate work.
- Tests run against compiled `lib/` -> **always `npm run build` before tests**.
- Do not run `npm audit fix --force`.
- Don't touch `mobile\`, `ai_service\`, or `flutter_device_test` unless required.
- Style: 2-space indent, double quotes, JSDoc, LF, ESLint `google`; `.cjs` tests are lint-ignored.
- Fixtures are snapshots: active attempt expires seed+5 min, cooldown seed+20 min -> reseed before verifying (`fixtures:test` reseeds).
- Never seed/clear `demo-networking-p1` from the rules suite (owns `demo-networking-rules`), the index suite (owns `demo-networking-indexes`), or the lifecycle suite (owns `demo-networking-lifecycle`).
- N1-10 rules-level ownership is **closed** by N2-04/N2-05; runtime per-endpoint ownership and revoked/deleted-identity handling remain N4/N5.

---

## 5. CURRENT STATE

**VERIFIED**
- Build + lint clean in `backend\functions`.
- **43/43** legacy regression tests (16 authorization + 6 auth + 5 health + 4 rules smoke + 7 API unit + 5 API HTTP).
- **91/91** N2-05 rules tests; **20/20** N2-06 index tests; **23/23** N2-07 lifecycle tests; **34/34** N3-02 content-read tests; **19/19** N3-03 content tests; **230/230** combined 11-file command.
- **17/17** fixture verification checks; **19/19** fixture tests; 424-document fixture set reproducible.
- Least-privilege rules compile and enforce the matrix; only `firestore.rules` differs from the N2-03 baseline.
- `firestore.indexes.json` holds 11 composite indexes matching the canonical plan; the static contract and live query shapes both pass.
- `data-model.md`, `schema-lock.md`, `fixtures-n2.md`, `rules-n2.md`, `indexes-n2.md`, `lifecycle-n2.md`, `catalog-n3.md`, `content-read-n3.md`, `content-n3.md`, `content-import-n3.md`, `ai-export-n3.md`, `api-contract.md`, `openapi.yaml` written and cross-linked.
- Publish/rollback, staging invisibility, purge order, tombstone retention, and client resurrection denial are verified.
- Rules, index, and lifecycle suite isolation proven (17/17 before and after each).
- **Deletion addendum (2026-11-18):** `POST /deleteAccount` executes the section 7 purge order and `ensureProfile` enforces the V-20 tombstone guard; `delete-account.http.test.mjs` 9/9 and `functions/tests/delete-account.test.cjs` 3/3.
- **N3-05 exporter verified:** `export-ai.cjs` validate/export/preview ran in namespace `demo-networking-aiexport-cli`; `ai-export.n3.test.mjs` 9/9 under the real rules; no `quizId`, checkpoint, answer key, or explanation in any generated section; D-09 lesson reads still allowed while `aiSections/**` reads are denied.
- **Combined backend regression 273/273** across the 16-file command (exit 0): fixtures 19, catalog 11, authorization 16, api-contract 7+5, delete-account 9+3, ai-export 9, content 19, content-import 14, content-read 34, firestore rules 91+4, indexes 20, lifecycle 23, auth 6, health 5, profile 8.
- **Flutter: `flutter analyze` 0 issues, `flutter test` 44/44** (7 suites: api_client 7, content_models 11, quiz_flow 7, screens 8, subnet_calculator 5, welcome_flow 5, widget_test 1). New tests cover login validation, Learn-nav navigation, the 3-step delete validation, quiz/submission focus mode, and result-screen tutor reopen.
- **Physical device `RKGYC042G6T`:** all five gaps verified end to end (sign-in, sign-out, delete with backend evidence, Learn nav, quiz focus mode), logcat clean.

**PENDING / NOT DONE**
- **Step 5 (N3) is complete.** N3-01..N3-07 done. Remaining courses (02-06) still carry the original thin content; populate them using the course-01 template without changing core architecture (out of N3 scope, deferred to N4/N7 or a content pass).
- Lesson bodies and media are imported by N3-04 into `v004` (validated, stage/publish/rollback verified); the reseeded `v001` fixtures still seed placeholder sections for the demo. Publishing `v004` is an explicit CLI action, not automatic on fixture seed.
- The local asset store serves SVGs over `http://<laptop-ip>:8081`; a deployed environment must supply `CONTENT_ASSET_BASE_URL` pointing to HTTPS Storage.
- Rules and indexes are not deployed; deployment is out of MVP scope.

**OPEN ISSUES (accepted/documented)**
- **V-20 tombstone guard is enforced in `ensureProfile`** since the deletion addendum (2026-11-18). Every remaining user-data mutation endpoint (N4/N5) must add the same guard inside its transaction before it is claimed enforced.
- **Deletion 503 (`DELETION_UNAVAILABLE`) has no dedicated forced-failure test**; the resume and fail-closed branches are covered, but the unexpected-failure path is only reachable by breaking Firestore mid-call.
- **Retention/purge is manual.** The 3-version policy is verified as an algorithm but no job runs it.
- **AI export has no automatic trigger.** Run `npm run ai:export:run` after a version is published (and again if approved prose changes); the local Python AI service is still a health stub, so retrieval/inference remains N5/N6 work.
- Token revocation/disabled state not enforced until token expiry (F-01, Medium). Reads remain possible for an unexpired token; writes are backend-only. The lifecycle suite confirms a purged profile is gone and writes are denied.
- 7 production advisories, 0 high/critical (F-04).
- No rate limiting (F-05).
- 503 branch still untested (F-03).
- Leftover `backend\index.backup.ts`; empty `.firebaserc`; emulators loopback-only.
- `displayName` minimum length is not enforced by rules (cap only); backend should trim/enforce 1-80.
- Unconstrained quiz lists fail closed; clients must filter by `courseId`.
- Firestore emulator does not enforce composite indexes; index existence rests on the static plan match. The file has not been deployed or accepted by a live project (out of MVP scope).
- TTL policies (idempotency `expiresAt`, 24 h) are documented in `indexes-n2.md` but not enabled; they require a deployed project.
- The course/quiz screens that will issue the indexed queries are not built; if a screen uses a different query shape, revise the index in the same change.
- No git -> no diff history; evidence lives in temp folder + docs.
- `firebase.json` script exclusion was not deploy-tested (deploy out of scope).

---

## 6. NEXT STEPS (in order)

**Step 0 - resume gate (do first).** Start emulators, build, lint, seed fixtures, then run the full 273-test command.

```powershell
Get-NetTCPConnection -LocalPort 9099,8080,5001 -State Listen -ErrorAction SilentlyContinue | Select-Object LocalPort
cd E:\Graduation_Project2_GitHub\networking-fundamentals\backend\functions
npm run build
npm run lint
npm run fixtures:test
npm run catalog:test
npm run fixtures:seed
npm run content:test
npm run ai:export:test
cd ..
npm run content:import:test
node --test .\tests\api-contract.http.test.mjs .\tests\auth.http.test.mjs .\tests\health.http.test.mjs .\tests\firestore.rules.test.mjs .\tests\firestore.rules.n2.test.mjs .\tests\indexes.n2.test.mjs .\tests\lifecycle.n2.test.mjs .\tests\content-read.n3.test.mjs .\tests\content.n3.test.mjs .\tests\content-import.n3.test.mjs .\tests\profile.http.test.mjs .\tests\delete-account.http.test.mjs .\tests\ai-export.n3.test.mjs .\functions\tests\api-contract.test.cjs .\functions\tests\authorization.http.test.cjs .\functions\tests\delete-account.test.cjs
```
Verified 2026-11-18 after the N3-05 pass: build/lint clean, fixtures 19/19, fixtures:verify 17/17, catalog 11/11, content 19/19, ai-export 9/9, import 14/14, full regression **273 / pass 273 / fail 0**, `flutter analyze` **No issues found**, `flutter test` **44/44**. If HTTP tests fail, the emulators are not running.

**Step 1 - Step 5 (N3): continue with N3-07 (content review).**
- Step 4 (N2) is complete; no N2 task remains. N3-01, N3-02, N3-03, N3-04, N3-05, and N3-06 are complete.
- Confirmed N3 queue: N3-01 catalog (done) -> N3-02 content read path (done) -> N3-03 Git-managed bilingual content (done) -> N3-04 importer/publish/rollback (done) -> N3-05 AI exporter (done) -> N3-06 Flutter reader (done) -> N3-07 content review.
- N3-05 is closed: approved AI sections are exported from the published version into server-only `aiSections/**`; quiz IDs, answers, and explanations are rejected; the D-09 read path is unchanged.
- Do not reopen N2 items. Retention/purge automation, TTL, and deployment are still out of N3.

**Verification after every step:**
```powershell
cd E:\Graduation_Project2_GitHub\networking-fundamentals\backend\functions
npm run build; npm run lint; npm run fixtures:test; npm run catalog:test; npm run content:test; npm run ai:export:test
cd ..
node --test .\tests\api-contract.http.test.mjs .\tests\auth.http.test.mjs .\tests\health.http.test.mjs .\tests\firestore.rules.test.mjs .\tests\firestore.rules.n2.test.mjs .\tests\indexes.n2.test.mjs .\tests\lifecycle.n2.test.mjs .\tests\content-read.n3.test.mjs .\tests\content.n3.test.mjs .\tests\content-import.n3.test.mjs .\tests\profile.http.test.mjs .\tests\delete-account.http.test.mjs .\tests\ai-export.n3.test.mjs .\functions\tests\api-contract.test.cjs .\functions\tests\authorization.http.test.cjs .\functions\tests\delete-account.test.cjs
```
Expected: build/lint clean, 19/19 fixtures, 11/11 catalog, 19/19 content, 9/9 ai-export, **273/273** regression (grows as later steps add tests).

---

## 7. HOW TO WORK WITH ME

- **One task at a time**, smallest appropriate change.
- Per task: what it is, why, exact files; **before/after**; implement; run build + lint + relevant tests; paste **real output**; check acceptance criteria; then give exact copy-paste PowerShell.
- Keep absolute paths (`E:\Graduation_Project2\...`); I inspect files myself.
- Plain, concrete language; explicit **VERIFIED / UNVERIFIED / NOT DONE / BLOCKED**; no premature "done".
- Don't repeat project info already given; ask only when evidence can't resolve something.
- Keep the status format: Task, Status, Implementation, Files changed, Commands, Build, Lint, Tests, Acceptance criteria, Remaining risks.

---

## Ready-to-paste opening message for the new session

> This is the handoff from my previous session. Read `E:\Graduation_Project2_GitHub\HANDOFF.md` carefully, confirm your understanding in a few lines, then continue from "Next Steps".
>
> Key context: the project lives at `E:\Graduation_Project2_GitHub\networking-fundamentals` (Windows/PowerShell, git repo on `main`). Step 3 (N1-06...N1-12 Standardized API Contracts) is complete. **Step 4 (N2 Data model & security rules) is complete**: N2-01 `backend\docs\data-model.md`; N2-02 `backend\docs\schema-lock.md`; N2-03 424-doc fixtures (17/17 verify, 19/19 tests); N2-04 least-privilege `backend\firestore.rules`; N2-05 91-test rules suite (`backend\tests\firestore.rules.n2.test.mjs`); N2-06 11 composite indexes (`backend\firestore.indexes.json`) with a 20-test contract/query suite (`backend\tests\indexes.n2.test.mjs`); N2-07 23-test lifecycle suite (`backend\tests\lifecycle.n2.test.mjs`) plus `backend\docs\lifecycle-n2.md`. **Step 5 (N3) is in progress:** N3-01 locked the 6-course bilingual catalog (`backend\functions\scripts\catalog.cjs`, `backend\docs\catalog-n3.md`, 11 tests); N3-02 verified the approved-content read path (`backend\docs\content-read-n3.md`, `backend\tests\content-read.n3.test.mjs`, 34 tests): D-09 direct Firestore SDK reads, no Functions read endpoints; D-10 catalog IDs/order/names locked; N3-03 added the Git content tree `backend\content` (`v003`, 6 courses, 12 bilingual lessons, 2 SVGs) with `backend\tests\content.n3.test.mjs` (19 tests); N3-04 added the validated importer/publish/rollback (`backend\tests\content-import.n3.test.mjs`, 14 tests); N3-05 added the approved AI knowledge exporter (`backend\functions\scripts\ai-export.cjs`, `export-ai.cjs`, `backend\tests\ai-export.n3.test.mjs`, 9 tests, contract `backend\docs\ai-export-n3.md`); N3-06 built the Flutter catalog/detail/lesson reader. Two N3 addenda landed after that: `POST /profile` provisioning and `POST /deleteAccount` (which executes the `data-model.md` section 7 purge and added the V-20 tombstone guard to `ensureProfile`); both are documented in `backend\docs\api-contract.md` 5.5/5.6 and `backend\docs\openapi.yaml`, with `delete-account.http.test.mjs` 9/9 and `functions/tests/delete-account.test.cjs` 3/3. The five UI gaps found by the test sweep are closed and verified on the physical device `RKGYC042G6T`. Do not widen the rules or add speculative indexes.
>
> Your first action must be Step 0 of "Next Steps": start the emulators if needed (Auth 9099 / Firestore 8080 / Functions 5001, project `demo-networking-p1`), build, lint, run `fixtures:test`, `catalog:test`, `content:test`, and `ai:export:test`, reseed, then run the 16-file 273-test command.
>
> Then continue **Step 5 (N3)** with N3-07 (content review and first-course end-to-end teaching quality). Confirmed queue: N3-05 AI exporter (done) -> N3-07 content review. Do not reopen N2. Retention/purge automation, TTL, and deployment remain out of N3. Work one task at a time, show before/after, run build/lint/tests and paste real output, then give me exact PowerShell to reproduce. Never mark anything complete without evidence.
