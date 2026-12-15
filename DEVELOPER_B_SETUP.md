# Developer B Setup Guide — Networking Fundamentals MVP (Windows + Physical Android Phone)

Welcome. This single document takes you from a **fresh Windows laptop** to a
working local setup: tools installed, project cloned, dependencies installed,
Firebase emulators running, test data seeded, the approved `v004` teaching
content published **into your local emulator only**, the SVG asset server
running, and the Flutter app built, installed, and tested on **your own
Android phone**.

You do not need to know the project's internal architecture. Follow the steps
in order. `networking-fundamentals/RUN_LOCAL.md` remains the deeper technical
reference, but you should not need it to complete this setup.

> **Safety first — local only.** Everything in this guide uses the Firebase
> **Emulators** on your own laptop (project `demo-networking-p1`, a demo
> project that only exists on your machine). Never run these setup commands
> against a real production Firebase project, and never run
> `firebase deploy`. Nothing in this guide publishes anything to Google's
> cloud.

### How the PowerShell windows work

You will use several PowerShell windows at the same time:

| Window | Purpose | Stays open? |
|---|---|---|
| Main window | One-off setup/verification commands | No — close anytime |
| Terminal 1 | Firebase Emulators (long-running) | **Yes, leave open** |
| Terminal 2 | Seeding data and publishing content (short commands) | Reuse for §E |
| Terminal 3 | SVG asset server (long-running) | **Yes, leave open** |
| Terminal 4 | Building/installing the app on your phone | Reuse for §G–§I |

Long-running terminals (1 and 3) must stay open while you work. Opening a new
window later means retyping its setup lines (for example the environment
variables in §E only affect the window where you set them).

---

## A. Before starting — install the tools

### Mandatory tools

| Tool | Version | Why it is needed | Official install link |
|---|---|---|---|
| Git | Current stable | Download (clone) the project and verify the revision | https://git-scm.com/downloads |
| Node.js | **24.x** (LTS) | Runs the backend scripts, tests, and Firebase CLI tooling (`engines.node` requires 24) | https://nodejs.org |
| Java / JDK 21 (Temurin recommended) | **21** | The Firestore Emulator is a Java program and will not start on other versions | https://adoptium.net |
| Flutter SDK | **3.47.9** (bundles Dart **3.13.7**) | Builds and runs the mobile app | https://docs.flutter.dev/get-started/install/windows |
| Firebase CLI | **15.x** (`firebase-tools`) | Starts the local Auth/Firestore/Functions emulators | Install with npm after Node.js: `npm install -g firebase-tools@15` — see https://firebase.google.com/docs/cli |
| Android Studio | Current stable | Installs and manages the Android SDK; also used by `flutter doctor` | https://developer.android.com/studio |
| Android SDK Platform Tools | Latest | Provides `adb`, used to talk to your phone over USB | Included with Android Studio; standalone: https://developer.android.com/tools/adb |

Notes:

- **No `google-services.json` file is needed.** The app initializes Firebase
  manually for the local demo project in
  `mobile/lib/core/firebase/firebase_bootstrap.dart`, so there is no extra
  Firebase project file to place into the repo.
- Android Studio's default SDK location is
  `%LOCALAPPDATA%\Android\Sdk`. This guide uses that default and shows how to
  find `adb` if yours is elsewhere (§G).

### Optional tool

| Tool | Version | Why |
|---|---|---|
| Python | 3.12 | **Optional.** Only needed if you want to run the local AI health stub (`ai_service`, port 8090). The Flutter app intentionally shows an "unavailable" state for AI tutoring; the setup and acceptance in this guide do **not** require Python. Install from https://www.python.org/downloads/ only if you want it. |

### A1. Install in this order (Main window)

1. Install **Git**, then **Node.js 24**, then **Java 21**, then
   **Android Studio** (accept the default SDK components when its setup
   wizard offers them).
2. Install the **Flutter SDK** by following the official Windows
   instructions, and add its `bin` folder to your `PATH` as they describe.
3. In a **new** PowerShell window (so PATH changes apply), install the
   Firebase CLI:

   ```powershell
   npm install -g firebase-tools@15
   ```

### A2. Verify your installation (Main window)

```powershell
git --version
node --version        # expect v24.x.x
npm --version
java -version         # expect a 21.x.x Temurin/OpenJDK line
flutter --version     # expect Flutter 3.47.9, Dart 3.13.7
firebase --version    # expect 15.x.x
if (Get-Command python -ErrorAction SilentlyContinue) {
  python --version    # optional; run only if Python was installed
} else {
  Write-Host "Python is not installed; skipping the optional Python check."
}
$adb = "$env:LOCALAPPDATA\Android\Sdk\platform-tools\adb.exe"
if (Test-Path -LiteralPath $adb) {
  & $adb version
} else {
  Write-Host "ADB was not found at the default SDK path; follow §G to find its actual location."
}
flutter doctor
```

Expected: the required commands print a version and exit without error.
Python is optional: if it was not installed, the guide skips that check
without treating it as a setup failure. The default-path ADB check is also
conditional; if ADB is not there, continue to §G, find the SDK's actual
`platform-tools\adb.exe` location, and use that full path in place of
`$adb` for later commands. When the default path exists, the `$adb` lines
print the ADB version (for example `Android Debug Bridge version 1.0.41`).

### A3. Accept Android licenses (Main window)

`flutter doctor` may report that Android licenses are not yet accepted.
Accept them interactively:

```powershell
flutter doctor --android-licenses
```

Follow the prompts (type `y` and press Enter for each license, or accept
all when offered). Afterwards run `flutter doctor` again.

**Expected result:** `flutter doctor` reports no issues, or only warnings
about optional components you have not installed. Fix any red errors it
reports (for example a missing Android SDK or Java) before continuing —
see §K Troubleshooting.

---

## B. Download the project (Main window)

Clone into a user-independent folder directly under your home directory.
This avoids any path tied to another developer's laptop. Both a fresh clone
and an existing clean clone are pinned below to the exact approved
implementation commit
`9628225942a50f8e56c560fca6822429ba027d0d` — verify that exact SHA after
checkout; do not rely on a branch tip alone.

### B1. Fresh clone

```powershell
cd $HOME
git clone https://github.com/damam881-blip/Graduation_Project2.git
cd Graduation_Project2
git fetch origin main
git switch --detach 9628225942a50f8e56c560fca6822429ba027d0d
git branch --show-current
git rev-parse HEAD
```

Expected output:

- `git branch --show-current` prints **nothing** (an empty line). That is
  expected in detached HEAD mode.
- `git rev-parse HEAD` → `9628225942a50f8e56c560fca6822429ba027d0d`
  (the approved implementation commit for this guide)

> **Detached HEAD is intentional.** Developer B is validating a specific
> approved implementation snapshot (`9628225942a50f8e56c560fca6822429ba027d0d`),
> not following whatever future changes land on `main` later. Stay on this
> exact commit for the whole setup, and always confirm it with
> `git rev-parse HEAD` after any checkout or fetch.

### B2. Existing clone

> **If the folder already exists:** `git clone` will fail with
> "already exists and is not an empty directory". Do **not** delete or
> overwrite an existing project folder.
>
> 1. Open a terminal in the existing clone and run `git status --short`.
> 2. **If that prints anything (the clone has local changes): stop.** Do
>    not overwrite, reset, or discard those changes, and do not switch
>    commits in that folder. Use a separate fresh clone directory instead
>    (for example
>    `git clone https://github.com/damam881-blip/Graduation_Project2.git Graduation_Project2-B`
>    from `$HOME`, then follow the fresh-clone steps in B1 using that
>    folder name). When using this alternative folder name in §B1, change
>    `cd Graduation_Project2` to `cd Graduation_Project2-B`. All subsequent
>    `$HOME\Graduation_Project2\...` paths must likewise use
>    `$HOME\Graduation_Project2-B\...`.
> 3. **If it prints nothing (the clone is clean):** pin it to the exact
>    approved commit:
>
> ```powershell
> cd $HOME\Graduation_Project2   # use your existing folder name if different
> git fetch origin main
> git switch --detach 9628225942a50f8e56c560fca6822429ba027d0d
> git rev-parse HEAD
> ```
>
> Verify that `git rev-parse HEAD` exactly matches
> `9628225942a50f8e56c560fca6822429ba027d0d`. Do not rely on switching to a
> branch tip alone or on a fast-forward pull — neither guarantees the
> approved revision; the exact SHA check above is what counts.
>
> **Folder-name note:** later sections use example paths such as
> `cd $HOME\Graduation_Project2\…`. If you chose a folder name other than
> `Graduation_Project2`, replace `Graduation_Project2` with your chosen
> folder name in all subsequent `cd $HOME\...` commands — or rename the
> folder to the standard name `Graduation_Project2` before proceeding
> to §C.

From now on, "repo root" means the `Graduation_Project2` folder you just
cloned (for example `$HOME\Graduation_Project2`).

---

## C. Install dependencies (Main window)

Do these in order. Windows Explorer paths below are relative to the repo
root.

### C1. Backend root — mandatory, do not skip

Run this first, from the repo root:

```powershell
cd $HOME\Graduation_Project2\networking-fundamentals\backend
npm install
```

**Why this step is required:** the backend test suites (in `backend\tests`)
import the `@firebase/rules-unit-testing` package, which is declared in the
**backend root** `package.json` — not in `functions`. Skipping this install
makes the full backend test suite fail with
`Cannot find package '@firebase/rules-unit-testing'`. This is the most
common setup mistake; do not skip it.

### C2. Functions — install, build, and lint

Continue in the same window:

```powershell
cd functions
npm install
npm run build
npm run lint
npm audit --omit=dev --audit-level=low
```

Expected results:

- `npm run build` (TypeScript) completes with no errors and produces the
  compiled files under `functions\lib` that the emulator will run.
- `npm run lint` (ESLint) reports no problems.
- The audit command excludes development dependencies (`--omit=dev`) and
  reports **0 production vulnerabilities**.

### C3. Flutter — fetch, analyze, and test

```powershell
cd $HOME\Graduation_Project2\networking-fundamentals\mobile
flutter pub get
flutter analyze
flutter test
```

Expected results:

- `flutter analyze` → `No issues found!`
- `flutter test` → `All tests passed!` (**56/56**)

### C4. Backend full test suite — after emulators are running (§D)

The full backend suite (303 tests) talks to the local emulators, so run it
in §D once the emulators are up. Expected result there:
`tests 303, pass 303, fail 0`.

---

## D. Start the Firebase Emulators (Terminal 1 + Main window check)

### D1. Make sure the ports are free (Main window)

```powershell
Get-NetTCPConnection -State Listen -LocalPort 9099,8080,5001,4000 -ErrorAction SilentlyContinue |
  Select-Object LocalAddress,LocalPort,OwningProcess
```

- **No output** → ports are free; continue.
- Ports are listed → an emulator (or another program) is already using them.
  If the Firebase Emulator UI at <http://127.0.0.1:4000> loads and the health
  check in D3 passes, emulators are already running — **reuse them; do not
  start a second copy.** Otherwise close the old terminal/program using
  those ports and retry.

### D2. Start the emulators (Terminal 1 — leave this window open)

```powershell
cd $HOME\Graduation_Project2\networking-fundamentals\backend
firebase emulators:start --only auth,firestore,functions --project demo-networking-p1
```

What this does: starts **only local emulators** using the checked-in
configuration (`backend\firebase.json` + `backend\.firebaserc`, project
`demo-networking-p1`): Auth on `9099`, Firestore on `8080`, Functions on
`5001`, Emulator UI on `4000`. Do not add a `--host` option — the config
file already binds correctly. Do **not** use any cloud/production project.

Wait until you see **`All emulators ready!`** in Terminal 1. Leave that
window open and untouched from now on (pressing keys there can stop things;
you will only return to it at shutdown, §L).

### D3. Health check (Main window)

```powershell
Invoke-RestMethod http://127.0.0.1:5001/demo-networking-p1/us-central1/health
```

Expected: a JSON response containing `"status":"ok"` and
`"service":"networking-backend"`. If this fails, the emulators are not
ready yet — re-check Terminal 1 for errors.

### D4. Run the full backend test suite (Main window, optional but recommended)

```powershell
cd $HOME\Graduation_Project2\networking-fundamentals\backend
$files = @(Get-ChildItem tests -Filter *.test.mjs | ForEach-Object { "tests\$($_.Name)" }) +
         @(Get-ChildItem functions\tests -Filter *.test.cjs | ForEach-Object { "functions\tests\$($_.Name)" })
node --test @files
```

Expected: `tests 303, pass 303, fail 0`. These suites use isolated emulator
namespaces and must not disturb the shared demo data you are about to seed.

This step is **optional**. It runs before fixture seeding (§E); if it fails
because fixture data is missing on a brand-new emulator, simply complete
§E first and then re-run this D4 command — the expected result is still
`tests 303, pass 303, fail 0`.

> **Remember:** emulators store data **in memory only**. Every time you
> stop and restart them, §E (seed + publish `v004`) must be repeated.

---

## E. Seed test data and publish v004 locally (Terminal 2)

Do this in a second PowerShell window (**Terminal 2**). The order matters:
fixtures first (they create the initial pointer), then publish `v004` on
top. **Never run `fixtures:seed` again after publishing `v004`** unless you
intentionally want to reset the demo environment back to fixture state.

### E1. Point the scripts at your local emulator (Terminal 2)

```powershell
cd $HOME\Graduation_Project2\networking-fundamentals\backend\functions
$env:FIRESTORE_EMULATOR_HOST = "127.0.0.1:8080"
$env:GCLOUD_PROJECT = "demo-networking-p1"
$env:CONTENT_ASSET_BASE_URL = "http://127.0.0.1:8081"
```

These three lines affect only Terminal 2. (The scripts also default to
`127.0.0.1:8080` / `demo-networking-p1` internally; setting them explicitly
makes the local-only targeting visible and safe.) The asset base URL matches
USB mode (§H): staged SVG URLs will use `http://127.0.0.1:8081`, which your
phone reaches through the USB reverse mapping.

### E2. Seed and verify test fixtures (Terminal 2)

```powershell
npm run fixtures:seed
npm run fixtures:verify
```

- `fixtures:seed` creates the emulator-only test accounts/data (424
  documents) **and switches the published-content pointer to the fixture
  version `v001`**. That is expected at this stage.
- `fixtures:verify` checks the seeded data. Expected:
  `checks 17, pass 17, fail 0`.

If verify reports the attempt-deadline check as failed because more than
~5 minutes passed since seeding, simply run `npm run fixtures:seed` then
`npm run fixtures:verify` again immediately (still before publishing), and
continue.

### E3. Validate the approved content (Terminal 2)

The Git content tree under `backend\content` is the approved source. Its
manifest version is **`v003`** (source version); the importer writes it out
as target version **`v004`** (published version). This difference is
intentional — do not "fix" either number.

```powershell
node scripts/import-content.cjs validate --version v004
```

Expected output includes `"version": "v004"`, `"ok": true`, checksum
`d996be32bf241a8e23f3ce8fe46920810589cb3581065c80343a876364189b51`, and
counts: 6 courses, 12 lessons, 18 quizzes, 12 checkpoint keys,
324 questions, **391 documents**, 2 assets. If `"ok"` is not `true`, stop
and do not stage/publish — read the listed errors.

### E4. Stage v004 into your local emulator (Terminal 2)

```powershell
node scripts/import-content.cjs stage --version v004 --project demo-networking-p1
node scripts/import-content.cjs preview --version v004 --project demo-networking-p1
```

Staging writes the 391 documents as a **staging** version and copies the 2
SVG files into `functions\.local\content-assets\v004\media\` (served in
§F). The preview should show `status: staging`, `validation.ok: true`, and
`activeVersion: v001` (not yet switched). Do not publish if validation is
not successful.

### E5. Publish v004 — local emulator only (Terminal 2)

```powershell
node scripts/import-content.cjs publish --version v004 --project demo-networking-p1 --actor audit-admin
node scripts/import-content.cjs preview --version v004 --project demo-networking-p1
```

The final preview must show: `version: v004`, `status: published`,
`activeVersion: v004`, `visibleToClients: true`, and successful validation
(`validation.ok: true`) with the checksum above, 6 courses / 12 lessons /
18 quizzes. Publishing only flips a pointer **inside your local emulator**;
nothing is deployed to any cloud project and no Functions are deployed.

> ⚠️ **From this point on, do not run `npm run fixtures:seed` again** unless
> you deliberately want to reset back to `v001` fixtures. If you do reset,
> repeat E2→E5 to return to published `v004`. Repeating all of §E is also
> required after every emulator restart (in-memory data).

---

## F. Start the SVG asset server (Terminal 3)

Lesson diagrams are served from your laptop over HTTP port `8081`. Start
this in **Terminal 3** (leave it open):

```powershell
cd $HOME\Graduation_Project2\networking-fundamentals\backend\functions
npm run content:assets:serve
```

Expected: `Serving …\.local\content-assets on http://0.0.0.0:8081`.
(Start it *after* §E staging, so the `v004` files exist.)

Check it from the Main window:

```powershell
(Invoke-WebRequest http://127.0.0.1:8081/v004/media/network-diagram.svg -UseBasicParsing).StatusCode
```

Expected: `200`. A `404` here usually means the §E staging process has not
been completed yet, or the asset server was started from the wrong
directory. (It is **not** caused by `CONTENT_ASSET_BASE_URL`: that variable
affects the URLs stored inside documents, not the asset server's ability
to locate files on disk.)

---

## G. Connect your Android phone (Main window)

1. On the phone, open **Settings → About phone** and tap **Build number**
   seven times to enable **Developer options**.
2. In Developer options, turn on **USB debugging**.
3. Connect the phone to the laptop with a USB cable (prefer the cable that
   came with the phone; choose "File transfer"/"USB tethering" mode if the
   phone asks what the connection is for).
4. On the phone, accept the **"Allow USB debugging?"** RSA prompt
   (tick "Always allow from this computer" if you wish).
5. Check the connection:

   ```powershell
   $adb = "$env:LOCALAPPDATA\Android\Sdk\platform-tools\adb.exe"
   & $adb devices
   ```

   Expected: one line like `<serial>    device`.
   - `unauthorized` → unlock the phone and accept the RSA prompt, then
     re-run `& $adb devices`.
   - No device listed → try another USB cable/port, re-toggle USB
     debugging, and confirm Developer options are enabled.
   - Several devices/emulators listed → note your physical phone's serial:
     the line for your physical phone says `device`. This guide always
     targets that one phone explicitly (see below) so ADB can never act on
     an emulator or another connected device by mistake.

Once your phone shows as `device`, store its serial in this window
(replace `YOUR-PHONE-SERIAL` with the exact serial from the list above):

```powershell
$phoneSerial = "YOUR-PHONE-SERIAL"
```

From now on, every device-specific ADB command in §§H–L is written as
`& $adb -s $phoneSerial ...`, so it always targets your physical phone —
even if an emulator or another device is also connected. The only
exception is the listing command `& $adb devices` itself, which just lists
connected devices. **PowerShell variables are not shared between separate
terminal windows:** the `$adb = ...` and `$phoneSerial = ...` lines are
repeated at the start of the §§H–L blocks so you can define them again in
each terminal where you use them (for example Terminal 4 in §I).

**If `adb.exe` is not at the default path:** Android Studio may have
installed the SDK elsewhere. Find it with:

```powershell
Get-ChildItem "$env:LOCALAPPDATA\Android" -Recurse -Filter adb.exe -ErrorAction SilentlyContinue
```

or open Android Studio → Settings → SDK Location and look in that folder's
`platform-tools` subfolder. Use the full path you find in place of `$adb`
in later commands. Because PowerShell variables are not shared between
windows, update the `$adb = ...` definition in every later PowerShell window
or command block that defines it in §§H–L. Keep the existing
`$phoneSerial` definition and `-s $phoneSerial` targeting unchanged.

---

## H. Connect the phone to your local emulators (USB reverse)

A physical phone cannot reach your laptop's `127.0.0.1` directly. USB
reverse mappings forward phone ports to your laptop:

```powershell
$adb = "$env:LOCALAPPDATA\Android\Sdk\platform-tools\adb.exe"
$phoneSerial = "YOUR-PHONE-SERIAL"   # replace with the serial from §G, in this window
& $adb -s $phoneSerial reverse tcp:8080 tcp:8080
& $adb -s $phoneSerial reverse tcp:9099 tcp:9099
& $adb -s $phoneSerial reverse tcp:5001 tcp:5001
& $adb -s $phoneSerial reverse tcp:8081 tcp:8081
& $adb -s $phoneSerial reverse --list
```

Expected `--list` output shows all four `UsbFfs tcp:…` mappings.

**Why the build flag in §I matters:** FlutterFire by default rewrites
`127.0.0.1` to `10.0.2.2`, an alias that only works inside the Android
Studio emulator. On a physical phone using USB reverse you must build with
`--dart-define=FIREBASE_EMULATOR_AUTOMATIC_HOST_MAPPING=false` so `127.0.0.1`
stays pointed at your laptop through the mappings above.

---

## I. Build, install, and launch the app (Terminal 4)

```powershell
cd $HOME\Graduation_Project2\networking-fundamentals\mobile
flutter build apk --debug `
  --dart-define=FIREBASE_EMULATOR_HOST=127.0.0.1 `
  --dart-define=FIREBASE_EMULATOR_AUTOMATIC_HOST_MAPPING=false `
  --dart-define=CONTENT_ASSET_BASE_URL=http://127.0.0.1:8081
```

Expected success output ends with:
`√ Built build\app\outputs\flutter-apk\app-debug.apk`.
Gradle/Kotlin deprecation warnings from Firebase plugins may appear; they
do not fail the build. If the build fails, no new APK is produced — read
the first error in the output (see §K) and fix it before installing.

```powershell
$adb = "$env:LOCALAPPDATA\Android\Sdk\platform-tools\adb.exe"
$phoneSerial = "YOUR-PHONE-SERIAL"   # replace with the serial from §G; Terminal 4 needs its own definition
& $adb -s $phoneSerial install -r build\app\outputs\flutter-apk\app-debug.apk
& $adb -s $phoneSerial shell am start -n com.example.networking_fundamentals/.MainActivity
```

Expected: install prints `Performing Streamed Install` then `Success`, and
the app opens on the phone. Install failures usually mean the phone is not
visible to ADB (repeat §G) — `adb install` cannot succeed without a
`device` entry from `& $adb devices`.

(Hot-reload alternative while developing:
`flutter run -d $phoneSerial` with the same three `--dart-define` flags,
from the `mobile` directory in Terminal 4, where `$phoneSerial` is defined
above.)

---

## J. Physical-device acceptance checklist

First record your device details in your notes (do not publish your serial):

```powershell
$adb = "$env:LOCALAPPDATA\Android\Sdk\platform-tools\adb.exe"
$phoneSerial = "YOUR-PHONE-SERIAL"   # replace with the serial from §G, in this window
& $adb -s $phoneSerial shell getprop ro.product.model
& $adb -s $phoneSerial shell getprop ro.build.version.release
& $adb devices
```

Then work through this checklist on the phone. Every item should pass
before you consider the setup accepted:

1. **Welcome screen** opens in English with Sign in / Create account /
   Explore as a guest.
2. **Arabic/RTL:** tap `عربي` — the UI switches to Arabic and mirrors
   right-to-left; tap `English` to switch back.
3. **Guest Mode:** tap **Explore as a guest** — the catalog loads from your
   local emulator.
4. **Six-course catalog:** all six courses are listed; course-01 is `Open`,
   courses 02–06 show locked ("Create an account to unlock" for guests).
5. **Course 01 access:** open course-01; both lessons are listed and open.
6. **Both lessons render:** lesson 1 shows its sections, the network-diagram
   SVG image, and `Content version v004`; lesson 2 shows its example block
   and the unavailable-video fallback text.
7. **SVG/media:** diagrams actually render (not a broken-image icon). If
   not, check §F (asset server) and §H (8081 mapping).
8. **Fixture sign-in (emulator-only test account):** sign in as
   `fixture-student-01@example.test` / `FixturePass123!`.
   - **Profile provisioning:** you land on the learning path/my-profile
     area and Terminal 1 logs the `profile` function executing.
9. **Sign-out:** Profile → Sign out securely → confirm; the app returns to
   the Welcome screen and public content remains available to guests.
10. **Offline lesson:** run `& $adb -s $phoneSerial reverse --remove-all`,
    force-stop the app
    (`& $adb -s $phoneSerial shell am force-stop com.example.networking_fundamentals`)
    — using the `$adb`/`$phoneSerial` variables defined at the start of
    this section in this window —
    relaunch it, re-enter Guest Mode, and reopen course-01 lesson 1 — the
    cached `v004` lesson must still display.
11. **Reconnect:** re-create the four reverse mappings from §H, relaunch,
    and confirm the catalog still loads with `v004` (no errors, no
    duplicates). Optionally re-run the §E preview command — executed from
    `backend\functions`, as described in §E — to confirm
    `activeVersion: v004`.
12. **Locked course as guest:** tapping a locked course shows the
    access-restricted dialog instead of opening it.

**Not failures:** Official quizzes/checkpoints and the AI Tutor
intentionally show "unavailable" states in this version — grading is
backend-authoritative and the AI service is a health stub only. That is the
designed behavior, not a setup problem. There is no official offline quiz
in the current scope.

Prior automated validation (2026-12-15) was performed using an
isolated copy of the owner's working tree, not a fresh GitHub clone:
backend 303/303, Flutter 56/56, clean analyze, Debug/Release APK builds.
Your physical-device run above is a separate acceptance gate.

Developer B's physical-device acceptance remains pending until this checklist
is completed.

---

## K. Troubleshooting

For every ADB troubleshooting command in this section, use the same
PowerShell window and define the variables explicitly. First replace
`YOUR-PHONE-SERIAL` with the serial for the physical phone shown as
`device` by `& $adb devices`:

```powershell
$adb = "$env:LOCALAPPDATA\Android\Sdk\platform-tools\adb.exe"
$phoneSerial = "YOUR-PHONE-SERIAL"
& $adb devices
& $adb -s $phoneSerial reverse --list
```

If ADB is not at the default path, replace the `$adb = ...` value with the
full path found using the §G SDK-location instructions. The
`$phoneSerial` selector is required for every device-specific ADB command;
only the device-listing command may omit `-s $phoneSerial`.

| Problem | Likely cause & fix |
|---|---|
| `flutter doctor` shows Android errors / licenses not accepted | Run `flutter doctor --android-licenses` (§A3); install the Android SDK via Android Studio (§A) and re-run `flutter doctor`. |
| Emulators fail to start / Java errors | The Firestore emulator needs **Java 21**. Check `java -version`; install Temurin 21 and ensure it wins on `PATH`, then restart Terminal 1. |
| `adb devices` shows `unauthorized` | Unlock the phone and accept the RSA prompt (§G). Re-run `& $adb devices` until it says `device`. |
| `adb devices` shows nothing | Enable Developer options + USB debugging (§G), try another cable/port, toggle USB debugging off/on. |
| Emulator ports already in use (`EADDRINUSE`) | Find the owner with the §D1 `Get-NetTCPConnection` command. If it is an old emulator you no longer need, close that terminal; otherwise reuse the running emulators (§D1). |
| App cannot reach emulators / catalog never loads | Confirm Terminal 1 shows `All emulators ready!`, the §D3 health check passes, the §H mappings exist (`& $adb -s $phoneSerial reverse --list`, using the variables defined immediately above in this troubleshooting window), and the APK was built with **all three** dart-defines from §I. |
| Phone behaves as if pointing at `10.0.2.2` | You built without `FIREBASE_EMULATOR_AUTOMATIC_HOST_MAPPING=false` (§H). Rebuild with the §I command; a TCP-open test alone does not prove SDK reads work — verify in the app UI. |
| SVGs / images do not load | Start the asset server (§F) and check port `8081` is mapped (§H); re-check §E staging copied files into `functions\.local\content-assets\v004\media\`; test the §F `Invoke-WebRequest` returns `200`. |
| App shows fixture `v001` content, missing/wrong pointer | Publish was skipped or fixtures were re-seeded after publishing. Repeat §E (seed → validate → stage → preview → publish → preview) and **do not** run `fixtures:seed` afterwards (§E warning). |
| Fixture login fails / unknown account | Emulators were restarted (in-memory data wiped) or §E was not completed. Repeat §E in Terminal 2, then sign in again with `fixture-student-01@example.test` / `FixturePass123!`. |
| Gradle/build failures | Re-run `flutter pub get` in `mobile`, confirm the JDK 21 and Android SDK from §A, check free disk space, and read the **first** error (later lines are usually consequences). Firebase-plugin Kotlin deprecation warnings alone are not failures. |
| `fixtures:verify` fails the attempt-deadline check | More than ~5 minutes passed since seeding. Run `npm run fixtures:seed` then `npm run fixtures:verify` immediately (§E2), before publishing. |
| PowerShell blocks npm/Firebase scripts (execution-policy error) | Only if you hit this specific error, run `Set-ExecutionPolicy -Scope CurrentUser RemoteSigned` once in PowerShell, then retry the command. This changes the execution policy for the current Windows user only (`CurrentUser` scope), not for the whole machine. |
| Functions return 404 / old code | You edited TypeScript without rebuilding, or emulators started before §C2. Run `npm run build` in `functions` and restart Terminal 1. |

---

## L. Shutdown

When you are done, close things down in this order:

1. **Terminal 3 (asset server):** press `Ctrl+C`.
2. **Terminal 1 (emulators):** press `Ctrl+C`. ⚠️ **Warning:** stopping the
   emulators permanently discards their in-memory data (accounts, published
   `v004`, progress). Next session must repeat §E before testing.
3. **Terminal 4 / Flutter sessions:** press `Ctrl+C` if `flutter run` is
   active.
4. **USB mappings (Main window):**

   ```powershell
   $adb = "$env:LOCALAPPDATA\Android\Sdk\platform-tools\adb.exe"
   $phoneSerial = "YOUR-PHONE-SERIAL"   # replace with the serial from §G, in this window
   & $adb -s $phoneSerial reverse --remove-all
   & $adb -s $phoneSerial shell am force-stop com.example.networking_fundamentals
   Get-NetTCPConnection -LocalPort 9099,8080,5001,8081,4000 -State Listen -ErrorAction SilentlyContinue
   ```

   The last command should print nothing (ports released).

Endpoints summary (all local): Emulator UI <http://127.0.0.1:4000>,
Auth `9099`, Firestore `8080`, Functions `5001`
(`http://127.0.0.1:5001/demo-networking-p1/us-central1`), assets `8081`.

**Optional AI health stub (Python only):** if you installed Python (§A),
you may run `python -m uvicorn main:app --host 127.0.0.1 --port 8090` from
`networking-fundamentals\ai_service` in its own terminal and check
`Invoke-RestMethod http://127.0.0.1:8090/health/live`. The app does not
require this for any acceptance step above.
