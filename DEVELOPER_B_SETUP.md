# Developer B setup — Networking Fundamentals MVP (Windows, local emulators)

Concise companion to `networking-fundamentals/RUN_LOCAL.md` (canonical runbook).
Validated 2026-12-15 from an isolated working-tree copy (not a GitHub clone):
backend 303/303, Flutter analyze clean + 56/56, Debug and Release APKs built.

## 0. Prerequisites (install once)

Node.js 24, Temurin/OpenJDK 21 (Firestore emulator), Flutter 3.47.9 / Dart 3.13.7,
Firebase CLI 15.x (`npm install -g firebase-tools`), Python 3.12, Android SDK
platform-tools + build-tools. Then:

```powershell
node --version; npm --version; firebase --version; java -version; flutter --version
flutter doctor
$adb = "$env:LOCALAPPDATA\Android\Sdk\platform-tools\adb.exe"
& $adb version
```

No `google-services.json` is needed: `mobile/lib/core/firebase/firebase_bootstrap.dart`
initializes Firebase manually for the demo emulator project `demo-networking-p1`
(apiKey `demo-api-key`). No machine IP or absolute path is hardcoded in code;
host/asset URLs come from `--dart-define` (see §4). Do not hardcode a DHCP address.

## 1. Get the approved code

After the owner commits/pushes the approved change set:

```powershell
git clone <owner-repo-url> networking-fundamentals-work
cd networking-fundamentals-work
git checkout <approved-commit>
```

Until then Developer B needs the owner's approved working-tree change set
(uncommitted files cannot be obtained from GitHub). A `git clone` of the old
baseline `c20dc0c` does **not** contain the approved changes.

## 2. Install dependencies and verify (exact build gate)

Backend root install is required for the rules/content test suites
(`@firebase/rules-unit-testing`); do not skip it.

```powershell
cd networking-fundamentals\backend
npm install
cd functions
npm install
npm run build
npm run lint
npm audit --omit=dev        # expected: found 0 vulnerabilities
npm run content:import:validate   # v004 ok, checksum d996be32...189b51, 391 docs, 2 assets

cd ..\..\mobile
flutter pub get
flutter analyze             # expected: No issues found!
flutter test                # expected: 56/56 passed
```

## 3. Start Firebase emulators and seed (separate PowerShell windows)

Config is already in `networking-fundamentals/backend/firebase.json` +
`.firebaserc` (project `demo-networking-p1`, singleProjectMode): Auth
`0.0.0.0:9099`, Firestore `0.0.0.0:8080`, Functions `0.0.0.0:5001`, UI `:4000`.
Do not pass `--host`; do not start a second copy if ports already listen.

```powershell
# Terminal 1
cd networking-fundamentals\backend
firebase emulators:start --only auth,firestore,functions --project demo-networking-p1
# wait for "All emulators ready!"
```

```powershell
# Terminal 2 (after Terminal 1 ready)
cd networking-fundamentals\backend\functions
npm run fixtures:seed       # expected totalDocuments: 424
npm run fixtures:verify     # expected 17/17; re-seed+verify immediately if the
                            # 5-minute attempt-deadline check goes stale
```

Emulator data is in-memory: restarting wipes users/documents; reseed when needed.
Never edit `backend/emulator-data` (ignored local export). Publish approved
content only after `content:import:validate` + `preview`; the approved target is
`v004` (`published`, checksum `d996be32bf241a8e23f3ce8fe46920810589cb3581065c80343a876364189b51`).
Full publish/rollback commands: `RUN_LOCAL.md` §8. Do not use the `v001` fixture pointer as teaching content.

Why two version numbers: `backend/content/manifest.json` is the approved
**source** tree and reports `v003` (courses/lessons/catalog inside it must match
`v003`). The importer CLI defaults its **target** version to `v004`
(`scripts/import-content.cjs`) and stamps every staged Firestore document with
`v004`; `content:import:validate` therefore reports `v004` with 391 staged
documents (1 version doc + 6 courses + 12 lessons + 18 quizzes + 12 checkpoint
keys + 18 quiz banks + 324 questions; 2 SVG assets listed separately). The
checksum is computed over the `v003` source bytes, so it is unchanged by the
target label. Do not "fix" either number to match the other.

Optional SVG asset server (needed for v004 lesson images):

```powershell
# Terminal 3
cd networking-fundamentals\backend\functions
npm run content:assets:serve   # http://0.0.0.0:8081  (backend/functions/.local/content-assets)
```

## 4. Build and run on a physical Android phone

Recommended: USB + `adb reverse` (no LAN/firewall dependency):

```powershell
$adb = "$env:LOCALAPPDATA\Android\Sdk\platform-tools\adb.exe"
& $adb devices   # expect <serial>  device
& $adb reverse tcp:8080 tcp:8080
& $adb reverse tcp:9099 tcp:9099
& $adb reverse tcp:5001 tcp:5001
& $adb reverse tcp:8081 tcp:8081
& $adb reverse --list

cd networking-fundamentals\mobile
flutter build apk --debug `
  --dart-define=FIREBASE_EMULATOR_HOST=127.0.0.1 `
  --dart-define=FIREBASE_EMULATOR_AUTOMATIC_HOST_MAPPING=false `
  --dart-define=CONTENT_ASSET_BASE_URL=http://127.0.0.1:8081
& $adb install -r build\app\outputs\flutter-apk\app-debug.apk
& $adb shell am start -n com.example.networking_fundamentals/.MainActivity
```

`FIREBASE_EMULATOR_AUTOMATIC_HOST_MAPPING=false` is required on a physical phone:
without it FlutterFire rewrites loopback to the Android-Studio-emulator-only
`10.0.2.2`. LAN alternative: discover the laptop Wi-Fi IPv4 (`ipconfig`), allow
Node/Java on ports 8080/9099/5001/8081 in Windows Firewall (Private), then build
with `--dart-define=FIREBASE_EMULATOR_HOST=<laptop-ip>`,
`--dart-define=FIREBASE_EMULATOR_AUTOMATIC_HOST_MAPPING=false`, and
`--dart-define=CONTENT_ASSET_BASE_URL=http://<laptop-ip>:8081`.

## 5. Physical-device acceptance (Developer B must record serial/model)

1. Welcome renders EN, switches to Arabic RTL and back.
2. Guest Mode: six-course catalog loads from Firestore; course-01 `Open`, 02–06 locked.
3. Course-01 opens; both lessons render, incl. the two SVGs (asset server on) and Markdown.
4. Sign in `fixture-student-01@example.test` / `FixturePass123!` (emulator-only fixture);
   profile provisioning logs `profile` function execution.
5. Offline: `adb reverse --remove-all`, force-stop, relaunch, reopen cached lesson;
   restore reverses and confirm pointer re-checks `v004` with no cache duplication.
6. Sign out; app returns to Welcome; shared v004 content remains (see `RUN_LOCAL.md` §6).

A second developer's device is accepted only after this manual run is actually
completed and recorded. Clean-copy CI-style validation does not replace it.

## 6. Full backend regression (needs emulators from §3 running)

```powershell
cd networking-fundamentals\backend
$files = @(Get-ChildItem tests -Filter *.test.mjs | ForEach-Object { "tests\$($_.Name)" }) +
         @(Get-ChildItem functions\tests -Filter *.test.cjs | ForEach-Object { "functions\tests\$($_.Name)" })
node --test @files   # expected: tests 303, pass 303, fail 0
```

Isolated suites use their own namespaces and must not clear `demo-networking-p1`;
re-check the published pointer is still `v004` afterwards.

## 7. Shutdown

`Ctrl+C` in each terminal, then optionally:

```powershell
$adb = "$env:LOCALAPPDATA\Android\Sdk\platform-tools\adb.exe"
& $adb reverse --remove-all
& $adb shell am force-stop com.example.networking_fundamentals
```
