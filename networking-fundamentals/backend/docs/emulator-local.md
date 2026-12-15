# Local Firebase Emulator (auth / firestore / functions)

**Status:** emulator configuration and approved v004 A17 reader/media path verified 2026-12-15. Two-account physical acceptance, reconnect/version refresh, and second-developer device acceptance remain.
**Baseline commit:** `c20dc0c`.
**Root that owns the config:** `networking-fundamentals/backend` (this repository).

The app talks to the emulators only. There is no production Firebase project and
no paid service in the MVP.

---

## 1. Why the backend root, not the older POC

`E:\P1_Firebase_Emulator_POC` is a legacy test bench. Its `firestore.rules` is a
deny-all stub:

```javascript
match /{document=**} { allow read, write: if false; }
```

and it only ships the `health` function. Running the app against it makes every
Firestore read/write fail with `permission-denied`, so it must not be used for
application work.

`networking-fundamentals/backend` carries the real, verified N2-04 rules, the
real functions (`health`, `me`, `profile`, `deleteAccount`, `studentAccess`,
`adminAccess`), the 11 composite indexes and the fixture scripts. Always start
the emulators from there.

---

## 2. Prerequisites

| Tool | Version used |
|---|---|
| Node.js | 24.x |
| firebase-tools | 15.34.2 |
| Java (Temurin JDK) | 21 (needed by the Firestore emulator) |
| Flutter | 3.47.9 / Dart 3.13.7 |

First run only: install and build the functions before starting the emulators.

```powershell
cd E:\Graduation_Project2_GitHub\networking-fundamentals\backend\functions
npm install
npm run build        # tsc -> functions/lib/*.js
```

---

## 3. Configuration that must stay in the repo

`backend/.firebaserc` — the emulator names itself after this project. An empty
`{}` makes firebase-tools start `demo-no-project`, and every app request fails
because the Flutter bootstrap uses `demo-networking-p1`.

```json
{
  "projects": {
    "default": "demo-networking-p1"
  }
}
```

`backend/firebase.json` — each emulator needs an explicit `host`. The physical
device reaches the laptop over Wi-Fi, so `localhost` is not enough.

```json
"emulators": {
  "auth":      { "host": "0.0.0.0", "port": 9099 },
  "functions": { "host": "0.0.0.0", "port": 5001 },
  "firestore": { "host": "0.0.0.0", "port": 8080 },
  "ui":        { "enabled": false },
  "singleProjectMode": true
}
```

> `firebase emulators:start --host 0.0.0.0` no longer exists in firebase-tools 15.
> The CLI answers `error: unknown option '--host'`; the `host` key in
> `firebase.json` is the supported replacement (`controller.js` reads
> `config.src.emulators[<name>].host`).

---

## 4. Start the emulators

```powershell
cd E:\Graduation_Project2_GitHub\networking-fundamentals\backend
firebase emulators:start
```

Expected output:

```
Detected demo project ID "demo-networking-p1"
Authentication  0.0.0.0:9099
Functions       0.0.0.0:5001
Firestore       0.0.0.0:8080
All emulators ready!
```

The Emulator Hub stays on `127.0.0.1:4400`. Guests/phones never need it.

---

## 5. Run the Flutter app against the emulator

```powershell
cd E:\Graduation_Project2_GitHub\networking-fundamentals\mobile
$laptopIp = (Get-NetIPAddress -AddressFamily IPv4 -InterfaceAlias "Wi-Fi" |
  Where-Object { $_.IPAddress -notlike "169.254.*" } |
  Select-Object -First 1 -ExpandProperty IPAddress)
flutter run -d RKGYC042G6T --dart-define=FIREBASE_EMULATOR_HOST=$laptopIp
```

`FIREBASE_EMULATOR_HOST` defaults to `127.0.0.1`, which is only correct for the
desktop/emulator-on-the-same-machine case.

Discover the current laptop Wi-Fi address with `ipconfig` or
`Get-NetIPAddress -AddressFamily IPv4 -InterfaceAlias Wi-Fi`; discover the
phone address with `adb shell ip addr show wlan0`. DHCP changes these values;
do not reuse an address from an earlier session. USB `adb reverse` is another
option: reverse ports 9099, 8080, 5001 and 8081, then use
`FIREBASE_EMULATOR_HOST=127.0.0.1` and
`FIREBASE_EMULATOR_AUTOMATIC_HOST_MAPPING=false`; FlutterFire's default
loopback rewrite to `10.0.2.2` only addresses the Android Studio emulator.

### Current A17 read-path verification status

On 2026-12-15 the A17 catalog failure was reproduced with debug-only,
credential-free request tracing. The installed build reported
`FIREBASE_EMULATOR_HOST=127.0.0.1`,
`FIREBASE_EMULATOR_AUTOMATIC_HOST_MAPPING=false`, and Firestore port 8080.
The direct Firestore SDK successfully fetched `system/publishedContentVersion`,
`contentVersions/v004`, and the ordered course query (six documents). The
repository then failed while serializing the returned docs into its persistent
cache: `JsonUnsupportedObjectError: ... Instance of 'Timestamp'`. v004 course
documents carry Firestore `createdAt`/`updatedAt` timestamps. This was a local
post-read serialization error, not a network, mapping, or authorization
failure. Timestamp values are now tagged/restored by the cache serializer; the
same A17 guest flow passed and showed the actual six-course catalog. No rules
were loosened.

The app catalog path uses Firestore SDK/gRPC directly; it does not call
Functions or Auth and does not fetch assets while listing courses. Required
USB mapping for the guest catalog is `tcp:8080→tcp:8080`. Auth 9099 and
Functions 5001 are configured for other flows; asset port 8081 is needed only
when the lesson reader fetches SVGs. The A17 read returned SDK success for all
three Firestore operations. Windows showed the ADB-forwarding socket connected
to the Firestore emulator listener. `firebase-debug.log` was empty; the
sanitized app SDK logs and established host forwarding socket are the available
request/response evidence.

Guest rules already permit reads of the published pointer, active version
metadata, and active course metadata; lessons have the existing course unlock
gate. The actual unauthenticated device catalog now succeeds, and no security
rules were changed.

The Android manifest carries `android:usesCleartextTraffic="true"` and
`android.permission.INTERNET` in `android/app/src/main/AndroidManifest.xml`
because the emulators speak plain HTTP; without cleartext permission the device
reports `Cleartext HTTP traffic to <host> not permitted`, and without INTERNET
release builds cannot reach the backend. The app calls Functions over REST
through `ApiClient` using the same `FIREBASE_EMULATOR_HOST` value
(`http://<host>:5001/demo-networking-p1/us-central1`).

### USB fallback when Wi-Fi is unavailable (must be verified)

`adb reverse` maps device loopback ports to the laptop. For the catalog, reverse
Firestore only; add Auth/Functions for flows that use them, and asset port
8081 only for lesson SVG rendering. Explicitly disable FlutterFire host mapping
as shown above. The A17 catalog was verified over this route:

```powershell
adb reverse tcp:9099 tcp:9099
adb reverse tcp:8080 tcp:8080
adb reverse tcp:5001 tcp:5001
flutter run -d RKGYC042G6T `
  --dart-define=FIREBASE_EMULATOR_HOST=127.0.0.1 `
  --dart-define=FIREBASE_EMULATOR_AUTOMATIC_HOST_MAPPING=false
```

---

## 6. Verification commands

Reachability from the laptop:

```powershell
$laptopIp = (Get-NetIPAddress -AddressFamily IPv4 -InterfaceAlias "Wi-Fi" |
  Where-Object { $_.IPAddress -notlike "169.254.*" } |
  Select-Object -First 1 -ExpandProperty IPAddress)
Test-NetConnection $laptopIp -Port 9099 -InformationLevel Quiet
Test-NetConnection $laptopIp -Port 8080 -InformationLevel Quiet
Test-NetConnection $laptopIp -Port 5001 -InformationLevel Quiet
```

Reachability from the phone (ICMP is blocked by Windows Firewall, so test TCP,
not `ping`):

```powershell
$adb = "C:\Users\HP\AppData\Local\Android\Sdk\platform-tools\adb.exe"
& $adb -s RKGYC042G6T shell "echo | toybox nc -w 3 $laptopIp 9099"
& $adb -s RKGYC042G6T shell "echo | toybox nc -w 3 $laptopIp 8080"
& $adb -s RKGYC042G6T shell "echo | toybox nc -w 3 $laptopIp 5001"
```

Accounts present in the Auth emulator:

```powershell
Invoke-RestMethod -Method POST `
  -Uri "http://127.0.0.1:9099/identitytoolkit.googleapis.com/v1/projects/demo-networking-p1/accounts:query" `
  -Headers @{ Authorization = "Bearer owner" } `
  -ContentType "application/json" -Body "{}"
```

The `/emulator/v1/projects/<id>/accounts` path only supports `DELETE` in this
version; listing uses `accounts:query` above.

Proof that the real rules are loaded (and not a deny-all stub):

| Request (unauthenticated) | Expected |
|---|---|
| `/v1/projects/demo-networking-p1/databases/(default)/documents/users/fake-uid` | `403 PERMISSION_DENIED` with a rule line reference |
| `/v1/projects/demo-networking-p1/databases/(default)/documents/system/publishedContentVersion` | `404 NOT_FOUND` (the rule allowed the read, the document is missing) |

A deny-all ruleset would answer `403` for both.

---

## 7. Known gaps (updated 2026-12-15 audit)

- **Functions dependency audit:** after the initial nine findings (2 critical,
  7 moderate), `firebase-admin` was updated from `14.5.0` to pinned `14.6.0`
  and the lockfile was refreshed through normal npm resolution. Final
  `npm audit --omit=dev` reports **0 vulnerabilities**; build, lint, and the
  complete backend suite passed afterward. Do not use `npm audit fix --force`.

- **Profile provisioning is now implemented.** Register and login call
  `ProfileApi.provision()` (`lib/core/api/profile_api.dart`), which sends
  `POST /profile` with the user's ID token through `ApiClient` to the Functions
  REST emulator (`http://<FIREBASE_EMULATOR_HOST>:5001/demo-networking-p1/us-central1/profile`).
  `DeleteAccountScreen` likewise calls `AccountApi.deleteAccount()` for
  `POST /deleteAccount`. The Functions emulator logs showed `profile`
  executions during device sign-in on 2026-12-15.
- **Flutter uses REST, not the `cloud_functions` callable SDK.** The app calls
  Functions through `http` + `ApiClient` with the shared
  `FIREBASE_EMULATOR_HOST`; `FirebaseFunctions.instance.useFunctionsEmulator`
  is not currently wired in `firebase_bootstrap.dart`. If a later task uses
  the callable SDK, it must wire `useFunctionsEmulator(emulatorHost, 5001)`
  first or calls will go to the production endpoint.
- **Emulator data is in memory.** Restarting the emulators clears Auth users,
  Firestore documents and fixtures. Re-seed with
  `npm run fixtures:seed` from `backend/functions` when needed (the seeded
  active attempt deadline is 5 minutes after seed; run `fixtures:verify`
  immediately after seeding).
- **Imported local media needs the asset server.** When the CLI publishes
  imported `v004` content, `npm run content:assets:serve` serves the staged
  SVGs on port 8081; set `CONTENT_ASSET_BASE_URL=http://<laptop-ip>:8081`
  before `import-content.cjs stage`. Fixture seeding restores active pointer
  `v001` afterwards. See `..\..\RUN_LOCAL.md` for full copy-paste commands.
