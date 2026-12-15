# HANDOFF.md

**Project:** Networking Fundamentals Learning Mobile Application - graduation MVP
**Handoff date:** 2026-12-15 (Revision 22 - N0–N3 closure continuation)
**Revision:** 23 records the SQLite/filesystem public-content cache, approved v004 lesson/media and bilingual A17 verification. Flutter analyze clean, Flutter **56/56**, backend build/lint pass, backend **303/303**. Account-isolation, owner advisory disposition, and clean-checkout gates remain open; N4 has not started. No commit/push.
**Last completed task:** persistent versioned public-content cache implementation and A17 v004 lesson/media/offline/RTL verification.
**Current phase:** N0–N3 closure in progress; see section 0.11 for the latest evidence and remaining gates.

---

## 0. AUDIT SNAPSHOT - 2026-12-15 (Revision 17)

**Baseline Git:** branch `main`, HEAD `c20dc0c57c590df6f2990ba2579128ad839fa4be`, `origin/main` the same commit (`git fetch`; ahead/behind 0/0). Work identified as the user's pre-existing docs (`Networking_Fundamentals_MVP_Complete_Handoff.docx`, untracked `.md`, `~$...docx`) was preserved untouched. **No commit or push was performed.**

### 0.1 Phase status (audited, not taken from old handoff)

| Phase | Status | Evidence / notes |
|---|---|---|
| N0 Foundation | VERIFIED for local MVP | Monorepo `backend`/`mobile`/`ai_service` builds and runs on Windows; emulator-only config; Flutter debug + release APK built; FastAPI health stub runs on 8090. No production deployment. `RUN_LOCAL.md` added because no root onboarding runbook existed. |
| N1 API contracts | VERIFIED | 6 documented REST endpoints (`health`, `me`, `studentAccess`, `adminAccess`, `profile`, `deleteAccount`); envelope/error catalog tests and HTTP tests pass (api-contract 7+5, auth 6, health 5, authorization 16, profile 8, delete-account 9+3 = 59). OpenAPI matches 6 paths. |
| N2 Data model/rules/indexes/lifecycle | VERIFIED | Rules suite 91+4, index suite 20, lifecycle suite 23, fixtures test 19, fixtures verify 17/17; rules/indexes/fixtures docs consistent. Known accepted security risks remain (token revocation window, 503 branch untested, no rate limiting, emulator does not enforce composite indexes). |
| N3 Content/catalog/importer/AI export/Flutter reader | VERIFIED with fixes + known UI gaps | Catalog 11/11, content 19/19, content-read 34/34, importer 14/14, AI export 9/9; isolated CLI lifecycle validate/stage/publish/export/rollback verified in `demo-networking-cliaudit`; `demo-networking-p1` temporarily published `v004` for device checks then rolled back to `v001` and reseeded. Flutter reader renders all section kinds (`text`, `example`, `image`, `video` fallback), guest gate/login works, CTAs wired. Mock `LearningPathScreen`, `ProfileScreen`/`SignOutScreen`, `QuizScreen`, AI tutor remain documented gaps. |

### 0.2 Fixes made during this audit (uncommitted)

1. `mobile/lib/features/content/domain/content_models.dart`: added `LessonSectionType.example`, parser for `'example'`, and `videoUrl` field/parse.
2. `mobile/lib/features/auth/courses/lesson_reader_screen.dart`: renders `example` sections as bilingual styled blocks; optional injected `ContentRepository` for tests; shared `_openQuiz()` guest gate so both checkpoint Check Answer and bottom-bar quiz entry show the login dialog with a working **Log In -> LoginScreen** navigation (previously checkpoint bypassed the gate and dialog Log In was a no-op).
3. `mobile/lib/features/auth/welcome_screen.dart`: wired **Explore as guest** to `CoursesCatalogScreen`.
4. `mobile/lib/features/auth/courses/courses_catalog_screen.dart`: wired **Create a free account** promo button to `RegisterScreen`.
5. `mobile/android/app/src/main/AndroidManifest.xml`: added `android.permission.INTERNET` (release manifest previously lacked it; debug variant had its own manifest). `usesCleartextTraffic="true"` remains intentional for local HTTP only.
6. `mobile/test/content_models_test.dart`: added `example` + `videoUrl` parsing assertions; new `mobile/test/lesson_reader_test.dart` widget test verifies intro/example/video-fallback rendering.
7. Docs: created `networking-fundamentals/RUN_LOCAL.md` (beginner PowerShell runbook); reconciled `backend/docs/emulator-local.md` (current IPs, Functions list, REST profile/delete wiring, asset server, seed timing) and `backend/docs/content-read-n3.md` section 9 (SQLite public-content cache and filesystem media cache).

### 0.3 Verification results (2026-12-15)

- Backend from `backend/functions`: `npm run build` PASS; `npm run lint` PASS. Per-suite node:test results (18 files): ai-export 9, api-contract.http 5, auth.http 6, content-import 14, content-read 34, content 19, delete-account.http 9, firestore.rules.n2 91, firestore.rules 4, health.http 5, indexes.n2 20, lifecycle.n2 23, profile.http 8, functions/api-contract 7, functions/authorization.http 16, functions/catalog 11, functions/delete-account 3, functions/fixtures 19. Full run: **tests 303, pass 303, fail 0, exit 0**.
- Fixtures in `demo-networking-p1`: seed 424 documents; `fixtures:verify` **checks 17, pass 17, fail 0** (must run immediately after seed because active attempt deadline is seed +5 min; a later verify failed 2 deadline-related checks until reseeded).
- Isolated CLI lifecycle (`demo-networking-cliaudit`): validate `v004` 391 documents / 6 courses / 12 lessons / 18 quizzes / 324 questions / 12 checkpoint keys / 2 assets; stage uploaded 2 SVG assets (`CONTENT_ASSET_BASE_URL=http://192.168.1.5:8081`); publish `v001 -> v004` exit 0; AI export validate/export/preview (24 sections, 1 batch) exit 0; rollback restored `v001` exit 0.
- `demo-networking-p1` device-content pass: staged/published `v004` with asset base URL `192.168.1.5:8081` while local asset server ran; after device checks rolled back `v004 -> v001`, ran `fixtures:seed` and `fixtures:verify` 17/17.
- Flutter: `flutter analyze` **No issues found!**; `flutter test` **45/45 passed** (8 test files). Debug APK built with `--dart-define=FIREBASE_EMULATOR_HOST=192.168.1.5`; release APK built and `aapt2 dump permissions` showed `android.permission.INTERNET`.
- AI service: uvicorn on `127.0.0.1:8090`; `GET /health/live` -> 200 `{"status":"ok","service":"networking-ai"}`; `python -m pip check` clean.
- Historical baseline audit: `backend` 0 vulnerabilities; `backend/functions`
  initially reported 9 transitive advisories (2 critical, 7 moderate). The
  current controlled remediation is recorded below; final
  `npm audit --omit=dev` is 0 vulnerabilities.

### 0.4 Physical device results (`RKGYC042G6T`, Android 16/API 36)

APK installed with `adb install -r`; phone TCP reachability to laptop `192.168.1.5:9099/8080/5001` confirmed OPEN. UI verified via `uiautomator dump` + screenshots (automation is ADB-driven; manual-only caveats below):

- Fresh state after `pm clear`: Welcome screen rendered; **عربي** switch showed Arabic localizations and RTL mirrored layout; switch back to English worked. **Create a free account** opened the register form; **Explore as guest** opened the real Firestore catalog (visible cards 01 Open, 02-06 Locked with "Create an account to unlock", all six confirmed by scrolling).
- Course detail and lesson reader loaded published `v004` content: lesson-02-02 rendered the styled `example` section text ("A home router gives a laptop...") visible as an inset block; lesson-01-02 rendered the video fallback text; lesson-01-01 showed the image section alt/caption (asset server on 8081 running). No Flutter exceptions in logcat scan.
- Guest checkpoint/quiz entry opened **Access Restricted** dialog; **Log In** navigated to `LoginScreen` (fix verified).
- Signed in as `fixture-student-01@example.test` / `FixturePass123!`; landed on learning path; emulator log showed `profile` function executed. Profile screen opened (static mock `Sara Ahmed` identity); Sign out securely -> confirmation -> Confirm sign out returned to Welcome.
- Known mock surfaces confirmed on device (not fixed by design): `LearningPathScreen` static roadmap/"Sara", `ProfileScreen`/`SignOutScreen` static identity/stats, `QuizScreen` static 10 questions, AI tutor mock. Manual-only interactions (physical typing of credentials/language taps) were executed via adb input and recorded in temp UI dumps; there is no Flutter integration test harness for these full flows.

### 0.5 N4 readiness assessment (assessment only - NO N4 code written)

**Foundations ready:** emulator/local runbook, REST API transport, Auth/Firestore SDK bootstrap, least-privilege rules with V-20 tombstone guard in `ensureProfile`, 11 composite indexes, fixture topology, Admin SDK importer/lifecycle patterns, backend/Flutter test harnesses, approved content read path (D-09), and physical device test loop.

**Not ready for blind N4 feature implementation; first N4 task must be a backend contract + mutation foundation task:**
1. No Functions endpoints yet for quiz attempt start/submit/answer, timer/cooldown enforcement, progress/unlock writes, or profile reads for UI; `api-contract.md` section 8 explicitly defers domain mutations to N4+. Extend `api-contract.md`/`openapi.yaml` and server tests before Flutter wiring.
2. Every new user-data mutation endpoint must enforce the V-20 tombstone guard inside its transaction; define attempt/quizState/idempotency transaction boundaries and error codes first.
3. Flutter `QuizScreen` is hardcoded static demo data (no attempt API integration); `LearningPathScreen`/`ProfileScreen` use static Sara data; `ProfileApi` only provisions, no profile fetch/update UI. These screens need real state/API wiring in N4 after contract exists.
4. AI service is only `/health/live`; the AI tutor UI is mock. Retrieval/inference and endpoint wiring remain N5/N6.
5. Content stays local-only: no deployed rules/indexes/Storage, asset URLs use LAN HTTP + cleartext traffic, and the app cache is local SQLite/filesystem only. Keep local-MVP scope until a deployment task.
6. Before production, retain the controlled dependency-remediation evidence
   and obtain owner disposition for the remaining operational risks: token
   revocation/disabled-user window (F-01), untested deletion 503 branch (F-03),
   no rate limiting (F-05), and `usesCleartextTraffic=true` production risk.
   Do not widen rules to fix client issues.

### 0.6 N3 final remediation and acceptance evidence (2026-12-15)

- **Locked-course interaction root cause:** `CoursesCatalogScreen._buildCourseList` used `InkWell(onTap: null)` for every locked course. Flutter disabled hit testing, so the visible Locked label had no corresponding user feedback. The earlier audit verified the label but did not tap a locked card. Fixed by making locked cards tappable only to a localized `Access Restricted` dialog. Guests see `Create an account to unlock` and can open Register; signed-in users see `Finish the previous course to unlock`. No locked path navigates to `CourseDetailScreen`. New `mobile/test/courses_catalog_test.dart` taps open/locked cards and asserts dialog, registration navigation, and no unauthorized detail navigation (3/3).
- **Registration verified (working implementation preserved):** On `RKGYC042G6T`, created unique disposable emulator account `n3.acceptance.20261215.1710@example.test` via the actual Flutter Register screen. Auth Emulator returned UID `WP7HRYeZOU256N9AhKxB6OosNLcg`, displayName `N3_Acceptance_User`; Functions emulator logged a `profile` invocation. Admin SDK read `users/{uid}` and confirmed matching UID/email/displayName, `role: student`, `status: active`, preferredLanguage `en`. Then signed out and logged in through the actual Flutter Login screen with the new credentials; app navigated to the learning-path screen. Create Account status: **VERIFIED**. No registration logic was rewritten. This account is disposable and remains only in current in-memory local emulator state.
- **Content/version finding (important acceptance caveat):** At final verification, `system/publishedContentVersion` in `demo-networking-p1` was `v001` with `fixture-checksum-v001`. The active lesson `lesson-01-01` had `Fixture summary for What is a Network?`, generated “Introduction...” text, `Fixture image`, and `https://example.test/fixtures/network.svg`. These are **test fixtures, not approved learning material**. The importer source `backend/content` manifest is `v003`; source includes all 6 courses / 12 ordered bilingual lessons, examples, 2 real local SVGs (`network-diagram.svg`, `ipv4-octets.svg`), a placeholder unavailable YouTube ID with bilingual fallback, and protected quiz answer data in separate server-only CSVs. Existing importer targets output version `v004`; `validate` reports 391 documents, 324 question-bank entries, 12 checkpoint keys, 2 assets. Importer tests (14/14) and earlier CLI validate/stage/publish/AI-export/rollback checks passed. No approved publication was left active for this pass: `demo-networking-p1` remains fixture v001. Do not label fixture v001 as final course content or silently publish a new version.
- **Physical device check:** rebuilt and reinstalled debug APK on `RKGYC042G6T`. Verified registration, account/profile creation, subsequent login, sign-out, guest catalog, and locked-course tap dialog; device displayed `Access Restricted` / `Create an account to unlock`. Earlier audit had verified Arabic RTL, reader example/video/image rendering against temporarily published v004, and guest quiz login navigation. Manual acceptance remains pending with the project owner.
- **Final verification after locked-card fix:** Flutter analyze 0 issues; Flutter test **48/48** (45 previous tests + 3 catalog interaction tests); debug APK build PASS; release APK build PASS, INTERNET permission confirmed. Backend full 18-file run remains **303/303**; build/lint PASS; fixture verify 17/17. This predates the controlled dependency remediation documented in section 0.12.
- **Scope classification:** Learning Path/quiz/profile static values, AI tutor mock, and authoritative quiz/checkpoint grading, randomized question generation, attempt limits/cooldowns, completion/progress persistence, and course unlocking are not implemented here; they remain N4+ integration boundaries or later offline/AI work. Public lesson/catalog/media persistence is implemented locally, while user mutations remain backend-authoritative. Sign-out calls Firebase Auth `signOut()` and clears account-scoped local unlock decisions before sign-out. No N4 mutation behavior was implemented.

---

---

## 0.9 N0–N3 closure continuation (2026-12-15, revision 21)

**This continuation supersedes the earlier “N0–N3 verified/closed” language above. N0–N3 are NOT closed yet. N4 remains unstarted.** No commit or push was made. The existing modified DOCX and all other pre-existing/untracked user files were left in place.

### Original finding → current disposition

| Finding / requirement | Disposition | Evidence / remaining work |
|---|---|---|
| Static `Sara Ahmed`, invented profile statistics/progress, and nonfunctional tabs | **FIX NOW — implemented** | Profile and Learning Path now use actual account/catalog data; no fabricated completion percentages. Tests cover identity/edit and tabs. N4 grading/progress remains an explicit unavailable state. |
| Quiz/checkpoint and AI mock behavior | **REMOVE OR REPLACE — implemented** | Replaced fake grading/questions and simulated AI response with honest unavailable states. No external AI integration added. |
| Offline content persistence | **IMPLEMENTED — device lesson/media pass** | SQLite stores versioned public catalog/lesson JSON; app-private filesystem stores SHA/byte-validated SVGs via atomic rename. UID-scoped unlock entries remain separate; protected quiz/user mutations are not cached. A17 restart/offline navigation reached the cached lesson and rendered the cached SVG. |
| IPv4 calculator correctness | **FIX NOW — implemented** | Pure subnet math supports `/0`–`/32`, RFC 3021 `/31`, `/32` host route, malformed input and VLSM fit/overflow; expanded widget/unit tests. |
| Approved content replaces fixture placeholders | **IMPLEMENT NOW — published locally** | `backend/content` manifest `v003` validated/imported as `v004` (391 documents: 6 courses, 12 lessons, 18 quizzes, 324 questions, 12 checkpoint keys, 2 assets). `demo-networking-p1` pointer is currently `v004`, `published`; do not run `fixtures:seed` unless deliberately restoring fixture `v001`. |
| A17 live Firestore/content read | **PASS for approved v004 reader/media path** | USB reverse mappings plus automatic host mapping disabled. A17 displayed course-01, both lessons, approved English content, SVG, video fallback, and v004. |
| Backend dependency advisories | **REMEDIATED** | `firebase-admin` was safely updated from pinned 14.5.0 to pinned 14.6.0; normal lockfile resolution and full backend regression passed. Final `npm audit --omit=dev`: 0 vulnerabilities. |
| Full automated checks | **PASS (latest run)** | Flutter `flutter analyze` clean; `flutter test` **56/56**; backend build/lint and prior complete suite **303/303**. |
| Asset URL portability | **PASS on A17** | `CONTENT_ASSET_BASE_URL=http://127.0.0.1:8081` with USB reverse preserved the approved versioned path; SVG bytes were validated against v004 manifest SHA/length before local persistence. |
| Runbook/security/read-path docs | **UPDATED, review remaining** | USB physical-device build instructions now disable FlutterFire automatic host mapping. A17 read failure after that fix and the distinction between LAN/USB and Android emulator are recorded. |
| GitHub comparison / accidental artifacts | **PARTIALLY VERIFIED** | `git fetch origin` succeeded; `main` remains aligned with `origin/main` at `c20dc0c`; all current work is local/uncommitted. `git -c core.whitespace=cr-at-eol diff --check` passes; default Git reports line-ending warnings for CRLF checkout files. Build outputs are ignored. |

### Latest verification details

- Current Flutter `dart format`, `flutter analyze`, and `flutter test`: **55 passed, 0 failed**.
- Android debug and release APK build commands completed; debug APK installed/launched on Samsung Galaxy A17 (`RKGYC042G6T`, Android 16/API 36). Release APK permission check: manifest includes `android.permission.INTERNET`. Kotlin Gradle Plugin deprecation warning remains informational.
- Backend `npm run build`, `npm run lint`, and complete explicit 18-file `node --test` run: **303 passed, 0 failed**. The attempted generic `node --test tests/` command was invalid because there is no `tests` directory under `backend/functions`; use the documented discovered-file command.
- Importer validation: `v004`, checksum `d996be32bf241a8e23f3ce8fe46920810589cb3581065c80343a876364189b51`, 391 documents, 2 SVG assets. A staging pass had accidentally produced `127.0.0.1` image URLs; this was caught before closure. Rolled back `v004 -> v001`, restaged with current laptop IP `192.168.1.4`, previewed, and republished `v004`. Both staged SVG URLs now use `http://192.168.1.4:8081/v004/...`. Asset server restarted detached; laptop HTTP request returned 200. Physical SVG read remains unverified because the Firestore catalog read is still failing.
- Device screenshot shows welcome screen without a fatal crash; Explore as guest navigates, but its catalog panel ends in offline/no-cache. LAN IPs at this run were laptop `192.168.1.4`, phone `192.168.1.3`, not the historical `192.168.1.5` / `192.168.1.2`. `RUN_LOCAL.md` now instructs discovering current addresses.
- Network connectivity of the app's Firestore SDK is not established by a successful raw TCP connection. The first USB-reverse build logged `Mapping Firestore Emulator host "127.0.0.1" to "10.0.2.2"`; that Android-emulator alias is not the physical A17. After adding the mapping opt-out and reinstalling/relaunching, the catalog still showed unavailable. Investigate Android gRPC routing and capture emulator request logs; do not loosen Firestore rules as a workaround.
- Full backend suite run exercises lifecycle tests that leave the shared `demo-networking-p1` pointer at fixture `v001`; after the run this was detected and approved `v004` was restaged/re-published (391 documents; checksum unchanged; SVG URLs use the current host `192.168.1.4:8081`). Final local content state is `v004` published. Do not rerun fixture seeding; verify pointer before owner demo.

### Owner acceptance checklist (ordered; do not infer pass from automation)

1. Start the documented emulators and asset server; verify the active pointer is approved `v004` (never fixture `v001`) and both SVG URLs return 200 from the phone's network.
2. Rebuild/install the physical A17 debug APK with either the current LAN IP or all USB reverse mappings plus `FIREBASE_EMULATOR_AUTOMATIC_HOST_MAPPING=false`; confirm live catalog and lesson reads, then inspect both SVGs in the reader.
3. Switch English/Arabic both directions; verify RTL and approved lesson strings; verify locked courses remain inaccessible to guests and unauthorized students.
4. Sign in to account A and account B in turn; confirm each sees only its own profile/unlock state. Sign out and confirm account-scoped Firestore cache is cleared.
5. Open an approved lesson online, force-stop/relaunch offline, and confirm the cached lesson remains readable; reconnect and verify the active version is revalidated. Treat image bytes as network-only.
6. Run the clean-checkout setup and the Flutter/backend gates; review current `npm audit --omit=dev` output with the owner and approve any dependency remediation before changing the lockfile.
7. Review remaining N0–N3 blockers and authorize closure only after the above device checks and advisory decision are recorded. N4 stays out of scope.

### Remaining closure gates (must complete before N0–N3 closure)

1. Resolve and reproduce the A17 client Firestore read against the active public pointer and course-01; verify Auth, catalog, lesson, SVG, Arabic/English, locked course, profile, logout, two-account cache separation, offline restart and reconnect on-device. Rebuild/reinstall final debug APK after changes.
2. Add platform-backed SQLite/filesystem cache tests (the current offline widget test uses `MemoryContentCacheStore`; the A17 lifecycle has been manually verified); run restart/invalidation/reconnect, storage-error, account switch/logout isolation tests. Confirm cache invalidation and lock behavior against emulator rules.
3. Obtain owner decision on a tested dependency remediation plan; do not call the known critical findings mitigated by documentation alone.
4. Keep formatter/analyzer/test/build gates green and rerun `git -c core.whitespace=cr-at-eol diff --check` after final edits.
5. Reconcile the original-vs-final defect matrix with actual evidence; update this handoff and the runbook with final device results, content publication state, advisory owner decision, and local-vs-remote review. Do not commit/push without approval.

**No phase closure claim is made here. No N4 work has started.**

---

## 0.10 A17 live catalog root cause and verification (2026-12-15, revision 22)

**The catalog transport is verified working; N0–N3 remain open. N4 remains unstarted.** No commit/push; pre-existing DOCX and all other working-tree content preserved.

### Reproduction, actual runtime, and trace

- Installed physical device: Samsung Galaxy A17 (`RKGYC042G6T`, Android 16/API 36). Installed `base.apk` SHA-256 matched the just-built local debug APK; install time was 2026-12-15 19:12:45. The build command was:
  `flutter build apk --debug --dart-define=FIREBASE_EMULATOR_HOST=127.0.0.1 --dart-define=FIREBASE_EMULATOR_AUTOMATIC_HOST_MAPPING=false --dart-define=CONTENT_ASSET_BASE_URL=http://127.0.0.1:8081`.
- Credential-free runtime config log confirmed: project `demo-networking-p1`; Auth `127.0.0.1:9099`; Firestore `127.0.0.1:8080`; Functions `http://127.0.0.1:5001/demo-networking-p1/us-central1`; assets `127.0.0.1:8081`; `automaticHostMapping=false`.
- Catalog UI call chain: `LearningPathScreen._load()` / `CoursesCatalogScreen._load()` → `ContentRepository.fetchCatalog()` → `FirestoreContentSource.readPointer()` (`system/publishedContentVersion`) → `readVersion()` (`contentVersions/v004`) → `readCourses()` (ordered `contentVersions/v004/courses`). This flow uses direct Firestore SDK/gRPC; no HTTP Functions/API call, Auth request, or asset fetch is needed for catalog rendering.
- USB maps present during repro: `tcp:8080→tcp:8080`, `tcp:9099→tcp:9099`, `tcp:5001→tcp:5001`. Firestore is the only one required by guest catalog; Auth/Functions are configured for other app flows. Port 8081 is only needed later when rendering remotely served SVGs and was not mapped in this catalog-only test.
- Sanitized A17 log sequence: `[content-read] success operation="get system/publishedContentVersion"`; success for `get contentVersions/v004`; success for `list contentVersions/v004/courses orderBy order`; `[content-catalog] received documents=6`; then before the fix `serialization-error type=JsonUnsupportedObjectError message=Converting object to an encodable object failed: Instance of 'Timestamp'`.
- Root cause was **not connectivity, host mapping, or Guest Mode authorization**. Firestore returns `createdAt`/`updatedAt` as Dart `cloud_firestore.Timestamp`. `ContentRepository.fetchCatalog()` immediately JSON-encoded raw docs for its persistent offline cache; `jsonEncode` did not support `Timestamp`, so the repository future failed and UI displayed a generic unavailable state even though the six records had already arrived.
- `backend/firestore.rules` grants public reads for `/system/publishedContentVersion`, the active published version, and active course metadata; course lessons remain gated by unlock state. No rules were weakened. The actual unauthenticated A17 catalog read succeeded after correction, independently demonstrating guest authorization on this path.
- Windows Firestore emulator process was Java emulator v1.22.0, project `demo-networking-p1`, bound `0.0.0.0:8080` (websocket 9150); Auth and Functions emulator processes listened on `0.0.0.0:9099` and `0.0.0.0:5001`; asset server listened on `0.0.0.0:8081`. During device reads, Windows showed ADB's local forwarding socket connected to the Firestore Java listener, and the Flutter SDK received successful results. Firebase CLI's standalone debug log was empty; the app-side successful SDK results plus the live ADB↔Firestore established socket provide the request/response evidence.

### Fix and result

- `mobile/lib/features/content/data/content_repository.dart` now serializes Firestore timestamps with an explicit type marker containing seconds/nanoseconds and restores them while decoding cached documents. Public payload remains versioned; data is not dropped or altered.
- Added `mobile/test/content_cache_serialization_test.dart`: six course documents containing Firestore `Timestamp` fields fetch online, persist successfully, then reload from a fresh repository while offline.
- Rebuilt and reinstalled the A17 debug APK with the same USB host/mapping defines. Local and pulled installed `base.apk` SHA-256 matched: `DBDA5338EAAED2967477796AE996A3D6E301148152BA8161B3463F82F0060DE0`. Runtime log showed the pointer, version, and ordered six-course reads all succeed, followed by persistent cache write and model/version validation completion. ADB UI hierarchy and screenshot `C:\Users\HP\AppData\Local\Temp\opencode\a17-v004-catalog-after.png` show “Six steps to a stronger foundation”, open “Networking Fundamentals”, and locked v004 courses. **Physical A17 live guest catalog: PASS.** No `PERMISSION_DENIED`, `UNAVAILABLE`, or serialization error in this run.

### Shared fixture pointer protection

- Investigation identified `backend/functions/tests/fixtures.test.cjs` as the suite side effect: it called `seedFixtures()` unconditionally, and `backend/functions/scripts/fixtures.cjs` hard-coded `demo-networking-p1`/`v001`.
- Test execution now sets `FIXTURES_PROJECT_ID=demo-networking-fixtures`; the seed script accepts that override while the deliberate `fixtures:seed` CLI still defaults to `demo-networking-p1`. Isolated fixture test passed **19/19**, and the complete backend suite passed **303/303** without moving the app pointer.
- After all backend tests, Admin SDK verified the shared app emulator pointer is `v004`, status `published`; pointer and version checksum both equal `d996be32bf241a8e23f3ce8fe46920810589cb3581065c80343a876364189b51`; ordered catalog query returned six IDs `course-01`…`course-06`, with bilingual course-01 title `Networking Fundamentals` / `أساسيات الشبكات`.

### Remaining acceptance gates

1. Verify course-01 detail and lesson reads on the A17, including both SVGs (map USB port 8081 when using USB reverse), Arabic/English, and locked-course interactions.
2. Verify account A/B isolation, logout cache cleanup, offline lesson after app termination/restart, reconnect/version refresh, and SharedPreferences-backed failure/storage behavior on-device.
3. Review the controlled dependency remediation and obtain owner disposition
   for the remaining operational risks; the final production-tree audit is
   zero vulnerabilities.
4. Complete clean-checkout/second-developer acceptance and final audit review. N0–N3 remain open until all applicable gates are accepted; do not start N4.

### 0.7 Final reader/media verification (2026-12-15)

- Captured a byte-preserving ADB screenshot from `RKGYC042G6T` while approved-source-derived `v005` was temporarily active. The local `network-diagram.svg` visibly rendered, confirming `flutter_svg` handles the approved SVG asset. Network fetch had also returned HTTP 200 with `image/svg+xml`.
- The same screenshot showed literal inline Markdown (`**bold**`, `*italic*`, backticks) in lesson text. Replaced the discontinued `flutter_markdown` dependency with maintained `flutter_markdown_plus`; lesson `text` and `example` sections now render Markdown with the existing readable typography. Added a widget regression assertion. Targeted reader test passed; full Flutter suite is **48/48**, analyzer clean, and debug/release builds pass.
- Cleanup/state: rolled `demo-networking-p1` from `v005` back to `v001`, ran `fixtures:seed` (424 docs) and immediately `fixtures:verify` (**17/17**). Final importer preview confirms active `v001` / `fixture-checksum-v001`. Stopped the local asset server on 8081.
- Final backend regression rerun: TypeScript build and ESLint pass; full suite **303/303** across 18 files. Expected Firestore permission-denied diagnostic log lines occur in negative authorization tests; test run exits 0.
- The earlier section 0.6 dependency reference to `flutter_svg` remains correct; `flutter_markdown_plus` is an additional Markdown renderer dependency. Physical registration/profile/login and locked-card interaction evidence remains as recorded there. No commit or push; N4 remains out of scope.

---

## 0.11 Approved v004 reader, media, and persistent-cache verification (2026-12-15, revision 23)

- `SqliteContentCacheStore` now replaces the production `SharedPreferences` JSON store. SQLite holds versioned public catalog/lesson JSON and cache metadata; app-private `content-assets/<version>/<sha256>` holds media bytes. Asset downloads require manifest SHA-256 and byte-count matches, write to a flushed temporary file, then rename before the metadata row is committed. No profile, progress, quiz answers, or user mutations are stored in this cache.
- A17 USB setup used `tcp:8080`, `9099`, `5001`, and `8081` reverse mappings and `FIREBASE_EMULATOR_AUTOMATIC_HOST_MAPPING=false`. The approved shared pointer remains `v004`, `published`, checksum `d996be32bf241a8e23f3ce8fe46920810589cb3581065c80343a876364189b51`; the ordered catalog remains `course-01` through `course-06`.
- A17 live reader evidence: course-01 opened with both approved lessons; lesson-01-01 showed approved English text, v004 label, example/image caption, and the locally persisted network diagram; the unavailable video path showed its approved fallback in the automated reader test. After force-stop and removing all reverse mappings, the app restarted, entered guest mode, reopened the cached course and lesson, and displayed the same v004 lesson content. The persisted SVG was present at `files/content-assets/v004/<sha256>` with 1,198 bytes and the expected SHA-256.
- A17 bilingual evidence: the same lesson switched to Arabic after restart/offline navigation; UI hierarchy showed `ما هي الشبكة؟`, `الدرس 1 من 2`, Arabic section text, mirrored header/control positions, and `إصدار المحتوى v004`. Switching language did not change the lesson or content version.
- Automated gates after the cache-prune correction: Flutter analyze clean and Flutter **56/56**. Backend remains build/lint clean and **303/303** from the isolated full run. The previously reported nine `backend/functions` production-tree advisories were remediated through the pinned Firebase Admin update; final audit is zero.
- Not yet accepted: two-account physical isolation/logout cleanup, reconnect/version-refresh lifecycle, clean-checkout/second-developer run, and owner disposition of advisories. N0–N3 closure is not claimed; N4 remains unstarted.

## 0.12 Final remediation run (2026-12-15, revision 24)

- Fresh `npm audit --omit=dev` initially reproduced the nine findings (2
  critical, 7 moderate). A controlled compatible update pinned
  `backend/functions` `firebase-admin` from `14.5.0` to `14.6.0`; normal npm
  lockfile resolution updated the Firestore/Google dependency graph and
  `websocket-driver` to `0.8.3`. No force fix, override, or manual lockfile
  edit was used. Final production audit: **0 vulnerabilities**.
- Post-remediation backend evidence: `npm install`, `npm run build`, `npm run
  lint`, `npm run content:import:validate`, and the explicit complete backend
  suite all passed; backend suite result **303/303**. The shared `demo-networking-p1`
  pointer was not seeded or changed by this run and must be rechecked before
  owner demo.
- Exact current working-tree validation copy was created at
  `C:\Users\HP\AppData\Local\Temp\opencode\working-tree-validation` with
  source/config/docs/untracked files and generated/runtime data excluded.
  In that copy: Flutter `pub get`, analyze, full tests **56/56**, and debug APK
  build passed. Its release build reached packaging but failed only after the
  temporary copy exhausted the system drive; this is an environment-capacity
  failure, not a source failure. The original checkout then produced a
  successful release APK (`56.9 MB`). The temporary copy and dependency
  sandboxes were removed afterward; the original checkout was not cleaned.
- Portability review found no developer-specific IP in application code.
  Published asset origins remain runtime-configurable; historical IPs occur
  only in documentation/tests or approved teaching examples. `RUN_LOCAL.md`
  now includes second-developer LAN/USB steps and the required automatic-host
  mapping setting.
- Final status remains: implementation and automation are strong, approved
  v004/device reader evidence is present, but two-account physical
  isolation/logout/reconnect acceptance and a second developer's real-device
  test are not available in this session. Therefore N0–N3 are **not closed**
  and N4 remains unstarted.

### Final gate matrix

| Gate | Implementation | Automated evidence | Physical-device evidence | Owner acceptance | Final status |
|---|---|---|---|---|---|
| Catalog and approved v004 | Pointer-anchored SDK read | Content/importer suites; v004 validation | A17 six-course catalog | Pending sign-off | PASS |
| Lesson details/reader | Versioned lesson model and sections | Reader widget tests | A17 course-01 lessons | Pending sign-off | PASS |
| Image/SVG rendering | Filesystem cache + `flutter_svg` | Reader/media tests | A17 SVG rendered; asset server 200 | Pending sign-off | PASS |
| Arabic/English/RTL | Bilingual model and locale UI | Localization/model tests | A17 Arabic/RTL and English return | Pending sign-off | PASS |
| SQLite content cache | Versioned SQLite metadata | Timestamp/cache tests | A17 app-private DB observed | Pending sign-off | PASS |
| Offline restart reading | Cached pointer/content fallback | Offline repository tests | A17 force-stop/restart navigation | Pending sign-off | PASS |
| Offline media | SHA/byte validation and atomic file rename | Media path covered by reader tests | A17 file SHA/1198-byte match | Pending sign-off | PASS |
| Reconnect/version refresh | Pointer revalidation and pruning | Backend lifecycle/version tests | Not fully exercised after reconnect | Required | OPEN |
| Two-account isolation | UID-scoped unlock records and backend rules | Rules/account tests | Not physically tested with A/B | Required | OPEN |
| Logout cleanup | UID unlock deletion + Firestore persistence clear | Code/analyzer/tests | Sign-out return observed; cleanup not inspected A/B | Required | OPEN |
| Security advisories | Firebase Admin parent update | Audit: 0 production findings; 303/303 | N/A | Review evidence | PASS |
| Clean working-tree copy | Portable source/runbook | Analyze, 56/56, debug passed; isolated release blocked by disk; original release 56.9 MB passed | N/A | Review evidence | PARTIAL |
| Second-developer portability | LAN/USB runbook and runtime overrides | Copy setup documented | Developer B device not tested | Required | OPEN |
| Flutter/backend regression | Existing test/build gates | Flutter 56/56; backend 303/303; build/lint | N/A | Review evidence | PASS |
| Final pointer/checksum | v004 published | Admin SDK exact checksum and six IDs | A17 v004 label | Pending sign-off | PASS |
| Final Git status | Uncommitted preservation | Status/diff reviewed | N/A | No staging/commit requested | PASS |
| Remaining risks/decisions | N4 boundaries retained | Docs updated | Owner actions listed above | Required | OPEN |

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

### 5.0 Current audit state (Revision 17 - 2026-12-15)

Use section 0 above as the authoritative current snapshot. Summary:
- **Baseline:** `main` = `origin/main` = `c20dc0c`; no commits/pushes during audit.
- **N0/N1/N2/N3:** verified for local MVP scope with fixes listed in section 0.2; backend 303/303 across 18 files; fixtures verify 17/17; Flutter analyze 0 issues and tests 45/45; AI health 200; device flows on `RKGYC042G6T` verified (see 0.4).
- **Current working tree intentionally uncommitted** (code/test/doc changes + pre-existing user handoff docx/md/lock); awaiting user review/approval before any commit/push. Exact diff shown in the final audit report.
- **N4:** not started; readiness assessment and blockers are in section 0.5.
- **Stale notes below (5.1-5.3):** preserved as Revision 16 historical reference only; where they conflict with section 0 (for example old test counts 273/44, old "guest buttons are no-ops", old "no profile provisioned", old stale docs), section 0 supersedes them.

### 5.1 Historical verified state (Revision 16 - 2026-11-18; kept for history)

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

### 5.2 Historical pending/not done (Revision 16; superseded by 5.0 where noted)

**PENDING / NOT DONE**
- **Step 5 (N3) is complete.** N3-01..N3-07 done. Remaining courses (02-06) still carry the original thin content; populate them using the course-01 template without changing core architecture (out of N3 scope, deferred to N4/N7 or a content pass).
- Lesson bodies and media are imported by N3-04 into `v004` (validated, stage/publish/rollback verified); the reseeded `v001` fixtures still seed placeholder sections for the demo. Publishing `v004` is an explicit CLI action, not automatic on fixture seed.
- The local asset store serves SVGs over `http://<laptop-ip>:8081`; a deployed environment must supply `CONTENT_ASSET_BASE_URL` pointing to HTTPS Storage.
- Rules and indexes are not deployed; deployment is out of MVP scope.

### 5.3 Historical open issues (Revision 16; superseded by 5.0 where noted)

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

**Current (Revision 17, 2026-12-15):** N3 is complete and the N0-N3 audit passed; **do not start N4 without explicit user approval**. Use `networking-fundamentals\RUN_LOCAL.md` for copy-paste startup/verification/device/shutdown commands. Before N4 implementation, create the N4 contract/mutation-foundation task described in section 0.5 (endpoints, error codes, transaction boundaries, V-20 tombstone guard, tests). **No commit/push of audit changes has been performed** - review exact `git diff`/status with the user first.

The historical N3 resume gate below is kept for traceability (test counts may now be higher; run the full discovered 18-file command or follow `RUN_LOCAL.md`).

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

---

## 0.13 Final N0–N3 evidence addendum (2026-12-15)

This dated addendum supplements — and for the items below supersedes — the
"Not yet accepted" rows in sections 0.11/0.12 and the final gate matrix.
Historical entries above are preserved unchanged. No commit/push has been
made; N4 remains unstarted.

- **Physical A17 offline/reconnect acceptance: PASS.** After force-stopping
  the app and removing all USB reverse mappings, the app restarted and the
  previously cached course-01 lesson reopened offline, rendering
  `Content version v004` and the approved lesson text. Mappings were then
  restored; the app re-checked the published pointer (`v004`, format 1,
  checksum `d996be32bf241a8e23f3ce8fe46920810589cb3581065c80343a876364189b51`),
  received and validated 6 catalog documents, and Guest Mode catalog access
  worked again. Read-only SQLite snapshots before reconnect, after online
  revalidation, and after a forced failed synchronization were logically
  identical (4 cache rows, 1 asset row; no duplication/corruption/
  unnecessary replacement), and the failed sync (`UNAVAILABLE`/
  `ECONNREFUSED`) preserved the last valid offline copy.
- **Account A/B isolation and logout cleanup: PASS (both accounts).**
  Account A signed out; Account B (`OgDXrfwXxxzvKLR3UO1NLm0DCfVZ`) signed in,
  read its own courseProgress documents successfully, and — via a temporary
  debug-only diagnostic using the authenticated client (removed afterwards,
  clean APK reinstalled) — received `PERMISSION_DENIED` for both
  `users/<A>` and `users/<A>/courseProgress/course-01` server reads. B's
  cache contained only B-scoped unlock rows. After the owner signed B out,
  FirebaseAuth logged the sign-out, the app returned to Welcome, zero
  B `unlock.<uid>` rows and zero occurrences of B's UID remained in the
  content-cache DB, and shared v004 content stayed intact (pointer, 6-course
  catalog, course-01 lessons, cached `lesson-01-01` payload, SVG asset record
  and 1,198-byte local file, SHA-256 `e4101bfd…d91454`). No passwords/tokens
  were exposed or used by the reviewer.
- **Clean isolated working-tree validation: PASS.** A separate copy of the
  current working tree (modified + untracked files; excluding `.git`, build
  outputs, `.dart_tool`, `node_modules`, `functions/lib`, emulator data,
  `.local`, `local.properties`, APKs and SQLite extracts) was validated at
  `C:\Users\HP\AppData\Local\Temp\opencode\clean-validation-20261215`
  (removed afterwards; original checkout untouched, git status identical
  before/after). Dependency installation was performed in the copy only,
  including the backend-root install that `RUN_LOCAL.md` §2 previously
  omitted (first full-suite attempt failed 7 suites on missing
  `@firebase/rules-unit-testing`; after the backend-root install it passed).
- **Backend: 303/303** (18 test files, exit 0), TypeScript build and ESLint
  clean. `content:import:validate` reported target `v004`, 391 documents
  (source tree `backend/content` remains `v003` by design: source version vs
  importer target version), checksum unchanged, and the shared
  `demo-networking-p1` pointer was byte-identical after the suite.
- **Flutter: analyze clean, tests 56/56.** Debug APK built
  (168,940,371 bytes, SHA-256 `211B1022…03B7AC9D`) and Release APK built
  (59,675,742 bytes, SHA-256 `ABCBB296…6AB73C`, `INTERNET` permission
  verified) in the isolated copy with the USB emulator defines.
- **Dependency audit:** `npm audit --omit=dev` in `backend/functions` reports
  **0 vulnerabilities** after the pinned `firebase-admin` 14.6.0 update
  (see `backend/docs/dependency-risk-2026-12-15.md`). Note: `RUN_LOCAL.md`
  `RUN_LOCAL.md` §7.5 has been corrected to report that verified production
  audit (0 vulnerabilities; development dependencies excluded).
- **Still NOT VERIFIED:** a fresh GitHub clone (changes are uncommitted;
  baseline `c20dc0c` does not contain them) and Developer B's physical-device
  run (guide: `DEVELOPER_B_SETUP.md`; canonical runbook: `RUN_LOCAL.md`).
- **Change-count reconciliation:** 64 = status entries before
  `DEVELOPER_B_SETUP.md` existed (41 M + 7 D + 16 collapsed `??` entries);
  65 = after adding it (41 + 7 + 17 entries, directories collapsed);
  **66 = exact file count** with `git status --short --untracked-files=all`
  (41 M + 7 D + 18 untracked files; `features/profile/` expands to 2 files).
  The 7 deletions are exactly the previously reviewed files: 5 quiz-related
  (`ai_tutor_quiz_restriction_screen.dart`, `quiz_screen.dart`,
  `quiz_result_screen.dart`, `quiz_submission_screen.dart`,
  `test/quiz_flow_test.dart`) and 2 duplicate navigation files
  (`app_bottom_nav_bar.dart`, `main_navigation_screen.dart`); no other
  deletions exist. By explicit owner decision (2026-12-15), the modified
  DOCX (`Networking_Fundamentals_MVP_Complete_Handoff.docx`) and the new
  Markdown handoff file (`Networking_Fundamentals_MVP_Complete_Handoff.md`)
  are **explicitly excluded by owner** from the current commit: preserved
  exactly as they exist in the working tree, removed from the proposed
  commit manifest, and not to be re-decided. Actual changed files remain
  66; the proposed commit count after excluding these 2 files is **64**.
- **Owner decision (2026-12-15): the 5 quiz-related deletions are explicitly
  owner-approved.** Approved deletions (do not restore):
  `networking-fundamentals/mobile/lib/features/auth/courses/ai_tutor_quiz_restriction_screen.dart`,
  `networking-fundamentals/mobile/lib/features/auth/courses/quiz_screen.dart`,
  `networking-fundamentals/mobile/lib/features/auth/courses/quiz_result_screen.dart`,
  `networking-fundamentals/mobile/lib/features/auth/courses/quiz_submission_screen.dart`,
  and `networking-fundamentals/mobile/test/quiz_flow_test.dart`.
  This approval covers only those five mobile UI/test files. It does **NOT**
  authorize deleting or changing protected quiz banks, the 324 quiz
  questions, checkpoint keys, or any existing backend assessment data;
  all such backend/protected assessment data is preserved untouched.
- **Owner-approved N4 quiz scope (recorded only; N4 not started):** build a
  new official quiz experience comprising a quiz introduction/instructions
  screen, a question-and-answer interface, navigation between questions, a
  remaining-time display, a submission confirmation, a results screen with
  score and pass/fail status, and retry/cooldown states, with
  backend-authoritative grading, timing, attempts, and progress updates.
  Planned APIs: `startQuiz`, `saveQuizAnswer`, `finishQuiz`, `getQuizStatus`.
  Previously documented assessment rules are preserved: 10 or 20 questions,
  15 or 30 minutes, 70% passing score, and a 30-minute cooldown after three
  failed attempts.
