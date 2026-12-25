# RUN_LOCAL.md - run and verify the networking-fundamentals MVP on Windows

Audit/verification date: **2026-12-15** (baseline commit `c20dc0c`).

This is the beginner-friendly PowerShell runbook for running the whole local
MVP on a Windows laptop plus a USB-connected Android phone:

- Firebase Emulators (Auth, Firestore, Functions) for project
  `demo-networking-p1`
- Flutter Android app
- Local Python/FastAPI AI service (offline deterministic retrieval over the
  validated server-only `v004` snapshot, exposed to the app only through the
  `invokeAi` backend proxy)
- Local SVG asset server for imported `v004` content (optional)
- Flutter lesson reader renders SVG images (`flutter_svg`) and inline Markdown
  (`flutter_markdown_plus`) from lesson text/example sections
- Backend/Flutter/AI verification commands

**Safety rules**

- This setup is for local development only. Do not deploy to production, do
  not add external AI providers, and do not modify anything under
  `networking-fundamentals\backend\emulator-data` (ignored exported data).
- The emulators hold data in memory. Restarting them wipes Auth users and
  Firestore documents; reseed fixtures and republish approved content as
  needed.
- Never run `npm audit fix --force`. The known transitive advisories in
  `backend\functions` are documented in
  `backend\docs\dependency-risk-2026-12-15.md`.
- The current Functions lockfile pins `firebase-admin` to `14.6.0`; after
  `npm install`, `npm audit --omit=dev` should report `found 0 vulnerabilities`.
- Approved source is `backend\content` manifest `v003`; importer output is
  `v004`. Fixture pointer `v001` is test data, not approved teaching content.
  Publish only after validating the source and checking the preview.
- The AI service accepts only the validated `v004` snapshot generated from
  the published server-only `aiSections/**` (`ai_service\.local\ai-sections-v004.json`,
  ignored by git). There is no silent fallback to `v003`.
- Local optional extension: after exporting the base snapshot, run
  `python ai_service/build_merged_snapshot.py` to merge the vetted local
  reference pack (`ai_service/reference/networking_reference_v004.json`) into
  the git-ignored v004 snapshot. The merged snapshot remains v004-validated
  (checksums recomputed) and gives grounded/cited answers for common networking
  topics beyond the 6 in-app courses.
- `networking-fundamentals\.env.example` documents local-only settings and a
  local dev token placeholder; never put real secrets there or in Flutter/APK.

---

## 1. Paths, ports, and accounts

| Item | Value |
|---|---|
| Repo root | `E:\Graduation_Project2_GitHub` |
| Project root | `E:\Graduation_Project2_GitHub\networking-fundamentals` |
| Backend / Firebase root | `...\networking-fundamentals\backend` |
| Functions package | `...\backend\functions` |
| Flutter app | `...\networking-fundamentals\mobile` |
| AI service | `...\networking-fundamentals\ai_service` (default run port `8090`) |
| Firebase project ID | `demo-networking-p1` |
| Auth emulator | `0.0.0.0:9099` |
| Firestore emulator | `0.0.0.0:8080` |
| Functions emulator | `0.0.0.0:5001` (base `http://127.0.0.1:5001/demo-networking-p1/us-central1`) |
| Emulator UI | `http://127.0.0.1:4000` |
| Local SVG assets | `0.0.0.0:8081` (`npm run content:assets:serve` in `backend\functions`) |
| Laptop Wi-Fi IP | DHCP-assigned; discover at run time (`ipconfig`) |
| Phone Wi-Fi IP | DHCP-assigned; discover with `adb shell ip addr show wlan0` |
| Physical device serial | `RKGYC042G6T` (Samsung Galaxy A17, `SM-A175F`, Android 16/API 36) |
| adb | `C:\Users\HP\AppData\Local\Android\Sdk\platform-tools\adb.exe` |
| Android app ID | `com.example.networking_fundamentals` |

Wi-Fi DHCP can change addresses. Check the current laptop address with
`ipconfig` and the phone address with `adb shell ip addr show wlan0`; never
copy an IP from an old verification session.

Fixture accounts (emulator only; password **`FixturePass123!`** for all):

| Email | Role / state |
|---|---|
| `fixture-student-01@example.test` | student, active; course-01/02 complete, course-03 in progress, course-04..06 locked |
| `fixture-student-02@example.test` | student, active; course-01 cooldown fixture |
| `fixture-admin@example.test` | admin, active |
| `fixture-disabled@example.test` | student, disabled (Auth mirror) |
| `fixture-deleted@example.test` | no live Auth user; tombstone fixture |

---

## 2. One-time setup (PowerShell)

Open PowerShell. Check the tools already installed on this laptop:

```powershell
node --version        # verified 24.15.0
npm --version         # verified 11.12.1
firebase --version    # verified 15.34.2
java -version         # verified Temurin 21.0.13 (Firestore emulator requires Java 21)
flutter --version     # verified Flutter 3.47.9 / Dart 3.13.7
python --version      # verified 3.12.10
& "C:\Users\HP\AppData\Local\Android\Sdk\platform-tools\adb.exe" version
flutter devices
```

On a fresh machine install Node.js 24, Java 21, Firebase CLI
(`npm install -g firebase-tools`), Flutter, Python 3.12, and Android SDK
platform-tools, then run `flutter doctor`.

Install backend dependencies and build the Functions TypeScript once (and
again after any `backend\functions\src\*.ts` change). First install the
backend-root dependencies: this step is required and must not be skipped,
because the full backend test suite depends on a package installed at the
backend root (`@firebase/rules-unit-testing`, from `backend\package.json`
devDependencies).

```powershell
cd networking-fundamentals\backend
npm install

cd functions
npm install
npm run build
```

Install Flutter packages:

```powershell
cd E:\Graduation_Project2_GitHub\networking-fundamentals\mobile
flutter pub get
```

AI service dependencies (FastAPI + uvicorn). If they are already importable
skip this; otherwise install them:

```powershell
python -c "import fastapi, uvicorn; print('fastapi/uvicorn ok')"
# If missing:
python -m pip install fastapi uvicorn
```

Connect the phone by USB, unlock it, enable **USB debugging**, and accept the
RSA prompt. Verify:

```powershell
$adb = "C:\Users\HP\AppData\Local\Android\Sdk\platform-tools\adb.exe"
& $adb devices
# Expected: RKGYC042G6T    device
```

---

## 3. Start the local stack (separate PowerShell windows)

Keep each long-running command in its own PowerShell window.

### Terminal 1 - Firebase Emulators

```powershell
cd E:\Graduation_Project2_GitHub\networking-fundamentals\backend
firebase emulators:start --only auth,firestore,functions --project demo-networking-p1
```

Wait for `All emulators ready!`. Expected Functions definitions:
`health, me, profile, deleteAccount, studentAccess, adminAccess`.
If port 9099/8080/5001/4000 is busy, see Troubleshooting.

Before starting another emulator process, check whether this stack is already
running:

```powershell
Get-NetTCPConnection -State Listen -LocalPort 9099,8080,5001,4000 `
  -ErrorAction SilentlyContinue | Select-Object LocalAddress,LocalPort,OwningProcess
try {
  Invoke-RestMethod http://127.0.0.1:5001/demo-networking-p1/us-central1/health
} catch {
  Write-Output "Functions health check failed; inspect the emulator terminal."
}
```

If the health request returns `status: ok` and the expected ports have
listeners, reuse the running emulators; **do not start a second copy**.
Emulator UI: <http://127.0.0.1:4000>.

### Terminal 2 - Seed the demo data (after Terminal 1 is ready)

```powershell
cd E:\Graduation_Project2_GitHub\networking-fundamentals\backend\functions
npm run fixtures:seed
npm run fixtures:verify
```

Expected: seeded `totalDocuments: 424`; verify `checks 17, pass 17, fail 0`.
`fixtures:seed` writes fixtures owned by the test harness only. Run verify
soon after seeding: the seeded active attempt deadline expires 5 minutes after
the seed, so a later verify can legitimately report the deadline check as
failed; re-run both commands if that happens.

### Terminal 3 - Local AI service (required for AI tutor chat)

Use this worktree path for the feature branch:
```powershell
cd E:\gp2-local-rag-sqlite\networking-fundamentals\ai_service
$env:AI_REQUIRED_CONTENT_VERSION="v004"
$env:AI_CONTENT_FILE=".local/ai-sections-v004.json"
$env:AI_INTERNAL_TOKEN="local-dev-internal-token"
$env:AI_DB_PATH="data/ai_tutor.db"   # local SQLite (gitignored)
$env:AI_KNOWLEDGE_DIR="reference"
# Optional real local LLM (leave commented for deterministic fallback):
# $env:LOCAL_LLM_URL="http://127.0.0.1:8088"
# $env:LOCAL_LLM_MODEL="Qwen3-0.6B-Instruct-Q4_K_M.gguf"
# $env:LOCAL_LLM_TIMEOUT_SECONDS="60"
# $env:LOCAL_LLM_MAX_TOKENS="256"
# $env:LOCAL_LLM_TEMPERATURE="0.2"
# $env:AI_MIN_EVIDENCE_SCORE="0.0"
python -m uvicorn main:app --host 127.0.0.1 --port 8090
```

Deterministic fallback (default): if `LOCAL_LLM_URL` is unset/unavailable, the service uses the existing grounded deterministic retrieval path (`grounded-retrieval-v1`) and still stores conversations in SQLite.

Optional real local LLM (CPU-only, separate terminal):
1. Download a trusted GGUF (recommended start: Qwen3-0.6B-Instruct Q4_K_M) into an ignored folder like `ai_service\models\`.
2. Download a Windows `llama.cpp` release with `llama-server.exe`.
3. Start server (conservative for i7-7600U/8GB):
```powershell
cd D:\path\to\llama.cpp
.\llama-server.exe -m "E:\gp2-local-rag-sqlite\networking-fundamentals\ai_service\models\Qwen3-0.6B-Instruct-Q4_K_M.gguf" -c 2048 -t 4 -ngl 0 --host 127.0.0.1 --port 8088
```
4. Verify: `Invoke-RestMethod http://127.0.0.1:8088/health`
5. Set `LOCAL_LLM_URL`/`LOCAL_LLM_MODEL` and restart AI service.
6. Benchmark: `cd E:\gp2-local-rag-sqlite\networking-fundamentals\ai_service; python scripts/benchmark_local_llm.py`


```powershell
cd E:\Graduation_Project2_GitHub\networking-fundamentals\ai_service
python -m uvicorn main:app --host 127.0.0.1 --port 8090
```

Check from another PowerShell window:

```powershell
Invoke-RestMethod http://127.0.0.1:8090/health/live
# Expected fields: status=ok, model=grounded-retrieval-v1,
# requiredContentVersion=v004, loadedContentVersion=v004,
# sectionCount=38, snapshotChecksum=<64-hex>, snapshotValidation=verified,
# ready=true
Invoke-RestMethod http://127.0.0.1:8090/health/ready
# Expected: status=ok, ready=true for the verified v004 snapshot;
# 503 when v004 is missing/invalid or a different version is loaded
```

The service is bound to `127.0.0.1` only and is not called by Flutter directly.
The Functions emulator proxy `POST /invokeAi` calls it with the shared
`X-Internal-Token`. Defaults match the local demo:
`AI_REQUIRED_CONTENT_VERSION=v004`,
`AI_CONTENT_FILE=.local/ai-sections-v004.json`,
`AI_SERVICE_URL=http://127.0.0.1:8090`, and
`AI_INTERNAL_TOKEN=local-dev-internal-token`. Override both the Functions
environment and the AI service environment with the same values if you change
them. See `networking-fundamentals\.env.example` for the local-only example
including `FIRESTORE_EMULATOR_HOST=127.0.0.1:8080` and
`GCLOUD_PROJECT=demo-networking-p1`.

What the current AI adapter is: a deterministic, offline, extractive retrieval
engine over the approved bilingual lesson prose (`model=grounded-retrieval-v1`).
It returns quoted approved sections with real structured citations, or an
honest "not covered in approved content" reply with no citations. It is **not**
a generative open-weight LLM; N5-01/N5-08 local-model benchmarking remains open.

Verification commands (from `networking-fundamentals\ai_service`):

```powershell
python -m pytest tests -q          # 36 passed
python evaluate.py                 # 200/200 corpus cases + 8 HTTP contract checks
```

If the AI service is stopped or times out, `invokeAi` returns 503
`SERVICE_UNAVAILABLE` and the Flutter chat shows a controlled retry state; the
rest of the app keeps working. While a quiz is active the backend rejects
`invokeAi` with 409 `ACTIVE_QUIZ` and the Flutter chat is hidden/blocked.

### Terminal 4 - Local SVG asset server (only needed for imported `v004` images)

Start it only if you published imported content containing local SVG assets:

```powershell
cd E:\Graduation_Project2_GitHub\networking-fundamentals\backend\functions
npm run content:assets:serve
# Serves ...\functions\.local\content-assets on http://0.0.0.0:8081
```

---

## 4. Network check (laptop + phone on the same Wi-Fi)

Find the laptop's current Wi-Fi IPv4 address:

```powershell
ipconfig | Select-String -Pattern "Wireless LAN adapter Wi-Fi" -Context 0,6
```

Read the current Wi-Fi IPv4 from the output. Use `$laptopIp` below:

```powershell
$laptopIp = (Get-NetIPAddress -AddressFamily IPv4 -InterfaceAlias "Wi-Fi" |
  Where-Object { $_.IPAddress -notlike "169.254.*" } |
  Select-Object -First 1 -ExpandProperty IPAddress)
$laptopIp
```

From the laptop:

```powershell
Test-NetConnection $laptopIp -Port 9099 -InformationLevel Quiet
Test-NetConnection $laptopIp -Port 8080 -InformationLevel Quiet
Test-NetConnection $laptopIp -Port 5001 -InformationLevel Quiet
```

From the phone (TCP test; ICMP ping is often blocked by Windows Firewall):

```powershell
$adb = "C:\Users\HP\AppData\Local\Android\Sdk\platform-tools\adb.exe"
& $adb -s RKGYC042G6T shell "echo | toybox nc -w 3 $laptopIp 9099; echo AUTH_TEST=\$?"
& $adb -s RKGYC042G6T shell "echo | toybox nc -w 3 $laptopIp 8080; echo FIRESTORE_TEST=\$?"
& $adb -s RKGYC042G6T shell "echo | toybox nc -w 3 $laptopIp 5001; echo FUNCTIONS_TEST=\$?"
```

All three should print `*_OPEN`. If they print `*_CLOSED`, allow Node.js /
Java / ports 9099, 8080, 5001 on the Private network in Windows Defender
Firewall, or use the USB fallback below.

### USB fallback (`adb reverse`) if Wi-Fi is unavailable

```powershell
$adb = "C:\Users\HP\AppData\Local\Android\Sdk\platform-tools\adb.exe"
& $adb -s RKGYC042G6T reverse tcp:9099 tcp:9099
& $adb -s RKGYC042G6T reverse tcp:8080 tcp:8080
& $adb -s RKGYC042G6T reverse tcp:5001 tcp:5001
# Only needed when opening lesson SVGs; not used by the catalog read.
& $adb -s RKGYC042G6T reverse tcp:8081 tcp:8081
```

Then use `127.0.0.1` as `FIREBASE_EMULATOR_HOST` (no LAN address needed).

---

## 5. Build and run the Flutter app on the physical phone

```powershell
$adb = "C:\Users\HP\AppData\Local\Android\Sdk\platform-tools\adb.exe"
cd E:\Graduation_Project2_GitHub\networking-fundamentals\mobile

# Physical phone over Wi-Fi. Discover a fresh laptop IP each session.
flutter build apk --debug `
  --dart-define=FIREBASE_EMULATOR_HOST=$laptopIp `
  --dart-define=FIREBASE_EMULATOR_AUTOMATIC_HOST_MAPPING=false `
  --dart-define=CONTENT_ASSET_BASE_URL=http://$laptopIp`:8081

# Install/update on the connected phone
& $adb -s RKGYC042G6T install -r "E:\Graduation_Project2_GitHub\networking-fundamentals\mobile\build\app\outputs\flutter-apk\app-debug.apk"

# Launch
& $adb -s RKGYC042G6T shell am start -n com.example.networking_fundamentals/.MainActivity
```

Or run directly with hot reload:

```powershell
flutter run -d RKGYC042G6T `
  --dart-define=FIREBASE_EMULATOR_HOST=$laptopIp `
  --dart-define=FIREBASE_EMULATOR_AUTOMATIC_HOST_MAPPING=false `
  --dart-define=CONTENT_ASSET_BASE_URL=http://$laptopIp`:8081
```

For USB reverse, the host mapping override is required: without it FlutterFire
rewrites `127.0.0.1` to the Android Studio emulator-only address `10.0.2.2`,
which is not the laptop from a physical phone. Build with:

```powershell
flutter build apk --debug `
  --dart-define=FIREBASE_EMULATOR_HOST=127.0.0.1 `
  --dart-define=FIREBASE_EMULATOR_AUTOMATIC_HOST_MAPPING=false `
  --dart-define=CONTENT_ASSET_BASE_URL=http://127.0.0.1:8081
```

A TCP-open test is not proof of successful Firestore SDK reads; verify the
catalog and lesson UI.

Useful device refresh/reset commands:

```powershell
$adb = "C:\Users\HP\AppData\Local\Android\Sdk\platform-tools\adb.exe"

# Reset the app to a clean first-run state (clears app-local Auth session)
& $adb -s RKGYC042G6T shell pm clear com.example.networking_fundamentals

# Inspect the current screen/UI labels (works for Flutter accessibility labels)
& $adb -s RKGYC042G6T shell uiautomator dump /sdcard/window.xml
& $adb -s RKGYC042G6T shell cat /sdcard/window.xml

# Check Flutter/runtime errors
& $adb -s RKGYC042G6T logcat -d -s flutter:I
```

`android.permission.INTERNET` is declared in
`mobile\android\app\src\main\AndroidManifest.xml`; `usesCleartextTraffic="true"`
is intentional for emulator HTTP in this local MVP (do not ship that
cleartext setting to production). The release manifest permission can be
checked after `flutter build apk --release --dart-define=...` with:

```powershell
& "C:\Users\HP\AppData\Local\Android\Sdk\build-tools\36.0.0\aapt2.exe" dump permissions `
  "E:\Graduation_Project2_GitHub\networking-fundamentals\mobile\build\app\outputs\flutter-apk\app-release.apk"
# Expected to include: uses-permission: name='android.permission.INTERNET'
```

---

## 6. Device smoke test (manual UI walkthrough)

After `flutter build apk ...` and install, verify in this order:

1. **Welcome:** app opens on the English welcome screen. Tap **عربي**; the
   screen switches to Arabic and mirrors right-to-left. Tap **English** to
   switch back.
2. **Create account entry:** tap **Create a free account**; the register form
   opens. Press Back to return.
3. **Guest catalog:** tap **Explore as a guest**. The catalog loads the six
   real courses from Firestore; course-01 is `Open`, courses 02-06 show
   `Locked / Create an account to unlock`.
4. **Course detail:** open course-01, then open lesson 1 and lesson 2. The
   lesson reader shows the ordered sections from the active content version.
5. **Guest assessment gate:** on a lesson, trigger the checkpoint / quiz
   button. The `Access Restricted` dialog appears; tap **Log In** and confirm
   it opens the Login screen (it is not a dead button).
6. **Locked course tap:** return to the catalog and tap course-02 while a
   guest. The `Access Restricted` dialog explains that an account is needed;
   **Create a free account** opens registration. Dismiss it and verify the
   locked course has not opened. For a signed-in user without an unlock,
   tapping it explains that the previous course must be completed; it remains
   inaccessible.
7. **Sign in + profile provisioning:** use
   `fixture-student-01@example.test` / `FixturePass123!` and **Sign in
   securely**. Confirm the app navigates to the learning path and the
   emulator terminal logs show `profile` function execution.
8. **Profile/sign-out:** use the Profile bottom tab, scroll down, open **Sign
   out securely**, confirm sign-out, and confirm the welcome screen returns.
 9. **Content media/example (with CLI `v004` published):** if you published
    `v004` (section 8) and started the asset server, lesson-01-01 shows the
    diagram image section and lesson-02-02 shows the styled example block.
    Lesson-01-02's placeholder video shows its fallback text. SVGs are rendered
    with `flutter_svg`; inline Markdown in lesson `text` and `example` content
    is rendered with `flutter_markdown_plus`.
10. **Registration:** use a new disposable `@example.test` address, complete
    the form, and confirm the success message. Check Emulator UI
    Authentication and Firestore or inspect through the Admin SDK to confirm
    the Auth account (including the trusted `role: student` custom claim),
    the corresponding `users/{uid}` profile (`role: student`,
    `status: active`), and that the learning path immediately shows the six
    published courses with real lock states. Sign out and log in with those
    credentials. Never use a real password or personal account for this check.

**A17 approved v004 verification (2026-12-15):** with the USB-reverse defines
above, the physical A17 read the published pointer/version and six-course
catalog, opened both course-01 lessons, rendered the approved reader content and
SVG, and showed the unavailable-video fallback. Production content persistence
uses SQLite for versioned public JSON and the app-private filesystem for
SHA/byte-validated SVGs; media files are atomically renamed into place. After
force-stop/restart with reverse mappings removed, guest navigation reopened the
cached course and lesson offline. Arabic switching showed the approved Arabic
lesson strings and RTL-mirrored layout without changing the lesson/version.
For USB mode, map 8081 when testing SVGs (the catalog does not fetch assets).

Two-account physical isolation, logout cleanup, reconnect/version refresh, and
clean-checkout setup remain owner acceptance gates. The cache never stores
profile, progress, quiz answers, or user mutations. Quiz/checkpoint grading,
results, learning-path progress and the grounded AI tutor chat are implemented
in the working tree; this file records the earlier 2026-12-15 physical-device
baseline, so any statement above about those features being unavailable is
historical for that baseline only.

### Second-developer USB/LAN procedure

Developer B must use the approved working-tree change set, not an older GitHub
clone, until the owner approves and shares/commits it. From the repository root:

```powershell
cd networking-fundamentals\backend\functions
npm install
npm run build
npm run lint
npm audit --omit=dev

cd ..\..\mobile
flutter pub get
flutter analyze
flutter test
```

For LAN, discover the current laptop IPv4 address with `ipconfig`, start the
emulators bound to `0.0.0.0`, start `npm run content:assets:serve`, and build
with `FIREBASE_EMULATOR_HOST=<current-laptop-ip>` and
`CONTENT_ASSET_BASE_URL=http://<current-laptop-ip>:8081`. For USB, first confirm
the asset server is listening, then run:

```powershell
adb reverse tcp:9099 tcp:9099
adb reverse tcp:8080 tcp:8080
adb reverse tcp:5001 tcp:5001
adb reverse tcp:8081 tcp:8081
adb reverse --list
flutter run -d <developer-device-serial> `
  --dart-define=FIREBASE_EMULATOR_HOST=127.0.0.1 `
  --dart-define=FIREBASE_EMULATOR_AUTOMATIC_HOST_MAPPING=false `
  --dart-define=CONTENT_ASSET_BASE_URL=http://127.0.0.1:8081
```

Do not hardcode a DHCP address into source or content. Verify both SVGs from
the phone, verify the active pointer is approved `v004`, and record the device
serial/model. A second developer's physical device is not accepted until that
manual run is actually completed.

---

## 7. Verification commands (copy-paste)

### 7.1 Backend build, lint, focused suites

```powershell
cd E:\Graduation_Project2_GitHub\networking-fundamentals\backend\functions
npm run build
npm run lint
npm run fixtures:test      # seeds + verifies fixtures
npm run catalog:test
npm run content:test
npm run ai:export:test     # 10 passed
npm run ai:snapshot:test   # 5 passed
npm run fixtures:seed
npm run fixtures:verify    # expected checks 17, pass 17, fail 0
```

### 7.2 Full backend regression (all 22 test files)

Requires the emulators from section 3 to be running on a clean in-memory
state (stop/restart them or clear `demo-networking-p1` Firestore/Auth data
first; do not run after manually publishing extra documents into the same
demo project).

```powershell
cd E:\Graduation_Project2_GitHub\networking-fundamentals\backend
$files = @(Get-ChildItem tests -Filter *.test.mjs | ForEach-Object { "tests\$($_.Name)" }) +
         @(Get-ChildItem functions\tests -Filter *.test.cjs | ForEach-Object { "functions\tests\$($_.Name)" })
Write-Output "Test files: $($files.Count)"   # 22
node --test @files
# Verified 2026-12-25: tests 355, pass 355, fail 0 (exit 0)
```

Isolated suites use their own Firestore namespaces
(`demo-networking-rules`, `-indexes`, `-lifecycle`, `-contentread`,
`-aiexport`, `-contentimport`) and never clear `demo-networking-p1`.
`fixtures:test` does seed `demo-networking-p1`; after the full command run
`fixtures:seed` and `fixtures:verify` again if you need fresh demo data for
the phone.

### 7.3 Flutter checks

```powershell
cd E:\Graduation_Project2_GitHub\networking-fundamentals\mobile
flutter analyze        # verified: No issues found!
flutter test           # verified: 215/215 passed (2026-12-25)
```

### 7.4 AI service check (RAG/SQLite/LLM)

- The service auto-creates `ai_service/data/ai_tutor.db` (gitignored) and applies migrations on startup.
- Default mode needs no model download and uses deterministic grounded retrieval fallback.
- Optional local LLM: run a local `llama.cpp` server with a small GGUF (e.g. Qwen3-0.6B-Instruct Q4_K_M, CPU-first, `-ngl 0`) and set `LOCAL_LLM_URL` before starting the AI service. If unavailable, fallback remains active.
- Conversation endpoints are backend-proxied (`invokeAi` + `aiSessions`); mobile never calls Python directly.

### 7.4a AI service check

```powershell
Invoke-RestMethod http://127.0.0.1:8090/health/live
# status : ok
# service : networking-ai
# model : grounded-retrieval-v1
# requiredContentVersion : v004
# loadedContentVersion : v004
# sectionCount : 38 (24 course + 14 local reference, after merge)
# snapshotChecksum : <64-hex>
# snapshotValidation : verified
# ready : True
Invoke-RestMethod http://127.0.0.1:8090/health/ready
# status : ok ; ready : True  (503 with the same fields if v004 is not ready)
```

From `ai_service`:

```powershell
python -m pytest tests -q     # 36 passed
python evaluate.py            # 200/200 + 8 HTTP checks, exit 0
```

The evaluation report is written to `ai_service\eval\report.json`; its
`humanAudit.status` stays `pending` until a reviewer scores the stratified
sample. `humanAudit` is not complete merely because the automated corpus passes.

### 7.5 Optional security audit snapshot (do not auto-fix)

```powershell
cd E:\Graduation_Project2_GitHub\networking-fundamentals\backend
npm audit --omit=dev --audit-level=low       # verified: 0 vulnerabilities
cd functions
npm audit --omit=dev --audit-level=low       # verified: 0 production vulnerabilities
```

Do not run `npm audit fix --force`. The production audit above excludes
development dependencies (`--omit=dev`); its verified result is 0 production
dependency vulnerabilities. See the dependency risk report for the historical
pre-remediation findings.

---

## 8. Optional: import, publish, and roll back `v004` content

The Git content tree under `backend\content` is the source of truth (manifest
`v003`); the validated importer's default target version is `v004`. Fixture
seeding always restores active pointer `v001`.

```powershell
cd E:\Graduation_Project2_GitHub\networking-fundamentals\backend\functions
$laptopIp = (Get-NetIPAddress -AddressFamily IPv4 -InterfaceAlias "Wi-Fi" |
  Where-Object { $_.IPAddress -notlike "169.254.*" } |
  Select-Object -First 1 -ExpandProperty IPAddress)
$env:CONTENT_ASSET_BASE_URL = "http://${laptopIp}:8081"

node scripts/import-content.cjs validate --version v004
node scripts/import-content.cjs stage --version v004 --project demo-networking-p1
node scripts/import-content.cjs preview --version v004 --project demo-networking-p1
node scripts/import-content.cjs publish --version v004 --project demo-networking-p1 --actor audit-admin

# Server-only AI sections derived from the published version
node scripts/export-ai.cjs validate --version v004 --project demo-networking-p1
node scripts/export-ai.cjs export --version v004 --project demo-networking-p1
node scripts/export-ai.cjs preview --version v004 --project demo-networking-p1

# Local v004 snapshot consumed only by ai_service (writes ai_service\.local\ai-sections-v004.json)
node scripts/export-ai-snapshot.cjs --version v004

# Merge local curated reference pack into the git-ignored v004 snapshot (optional but recommended)
cd ..\..\ai_service
python build_merged_snapshot.py
cd ..\backend\functions

# Restore the fixture pointer afterwards
node scripts/import-content.cjs rollback --version v004 --restore v001 --project demo-networking-p1 --actor audit-admin
npm run fixtures:seed
npm run fixtures:verify
```

Start the asset server (Terminal 4) before testing images on the phone. The
`stage` command copies the two SVG assets to
`backend\functions\.local\content-assets\v004\media\`. The snapshot exporter
requires local emulator environment (`FIRESTORE_EMULATOR_HOST=127.0.0.1:8080`,
`GCLOUD_PROJECT=demo-networking-p1`), the active pointer `v004`, a published/
validated version, and the exported `aiSections/**`; it fails closed otherwise.
The snapshot file is git-ignored and contains a canonical JSON SHA-256
`snapshotChecksum`, per-section checksums, and `courseTitle`/`lessonTitle`/
`sourceSectionRefs` provenance; the AI service rejects tampering or a version
other than `v004`.

---

## 9. Shutdown

Press `Ctrl+C` in each running terminal (asset server, AI service, Flutter
`run`, emulators). Then optionally clean up:

```powershell
$adb = "C:\Users\HP\AppData\Local\Android\Sdk\platform-tools\adb.exe"
& $adb -s RKGYC042G6T reverse --remove-all
& $adb -s RKGYC042G6T shell am force-stop com.example.networking_fundamentals

# Confirm emulator ports are released
Get-NetTCPConnection -LocalPort 9099,8080,5001,8090,8081 -State Listen -ErrorAction SilentlyContinue
```

Emulator state is in memory, so stopping emulators discards seeded data.
Do not delete `backend\emulator-data`; it is ignored local emulator-export
data.

---

## 10. Troubleshooting

| Symptom | Check / fix |
|---|---|
| Emulators fail to start: `unknown option '--host'` | Do not pass `--host`; `firebase.json` already has host `0.0.0.0` for Auth/Firestore/Functions. |
| Emulators start under `demo-no-project` | `backend\.firebaserc` must pin `demo-networking-p1`; do not replace it with `{}`. |
| `EADDRINUSE` / port already in use | Find the listener with `Get-NetTCPConnection -LocalPort 9099,8080,5001,4400,4000 -State Listen`, stop the old emulator window/process, then retry. |
| Functions return 404 / old code | Re-run `npm run build` in `backend\functions`, restart emulators. |
| Auth login fails with wrong/unknown account | Emulators restarted and lost in-memory Auth users; run `npm run fixtures:seed` again. |
| Phone shows network error / cannot reach emulator | Verify same Wi-Fi, current laptop IP (`ipconfig`), Windows Firewall allows 9099/8080/5001, phone TCP checks are OPEN, and APK was built with the current `FIREBASE_EMULATOR_HOST`. Or use `adb reverse` with `127.0.0.1`. |
| Phone cannot load `v004` images | Start `npm run content:assets:serve` in `backend\functions`, set `CONTENT_ASSET_BASE_URL=http://<laptop-ip>:8081` before `stage`, and ensure port 8081 is reachable from the phone. |
| `fixtures:verify` fails `active-and-stale-attempt-deadlines` | More than 5 minutes passed since `fixtures:seed`; run `fixtures:seed` then `fixtures:verify` again immediately. |
| `flutter build` shows Gradle/KGP deprecation warnings | Warnings are from current Firebase plugins and do not fail this build; dependency upgrades were intentionally not done in this audit. |
| Need a clean app state for testing | `& $adb -s RKGYC042G6T shell pm clear com.example.networking_fundamentals`. |
| `uiautomator dump` says null root node | App may still be starting or an animation/overlay is active; wait a second, dismiss notification shade/background apps, and retry. |
