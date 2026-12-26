# Windows Setup (Networking Fundamentals)

This guide is for a developer who already has a normal Flutter/backend development environment and needs the **project-specific** extras for this repo.

## 1) Standard prerequisites (assumed / install normally)
- Git
- Flutter SDK + Dart (project tested with Flutter 3.47.9 / Dart 3.13.7 in this workspace)
- Android SDK command-line tools + platform-tools (`adb`) and a JDK (project built with JDK 21 in this workspace)
- Node.js + npm (for Firebase Functions/emulators tooling)

Android Studio is **not required** if Flutter/Android SDK CLI tools and ADB are configured.

## 2) Project-specific extras (required)
### Python (for local AI service)
- Python 3.12.x (project AI service tests run on Python 3.12 in this workspace)
- `pip` and venv

Setup:
```powershell
cd <repo>\networking-fundamentals\ai_service
python -m venv .venv
.\.venv\Scripts\Activate.ps1
python -m pip install --upgrade pip
python -m pip install -r requirements.txt
Copy-Item .env.example .env  # then edit values
```

The SQLite database is created automatically by migrations on startup at `AI_DB_PATH` (default `data/ai_tutor.db`). No separate DB server is required.

### Firebase CLI + emulators (for local backend integration)
- Firebase CLI (`firebase-tools`)
- Existing config: `networking-fundamentals/backend/firebase.json` (Auth 9099, Firestore 8080, Functions 5001, UI 4000)

Setup:
```powershell
npm install -g firebase-tools
cd <repo>\networking-fundamentals\backend
# provide required .env values (see backend/.env.example and functions env needs)
firebase emulators:start
```

## 3) Optional (for full local Qwen3 inference)
Qwen3/llama.cpp are optional for basic app/backend startup when deterministic fallback is acceptable; they are required for full local LLM-generated answers.

- `llama.cpp` Windows CPU runtime (`llama-server.exe`)
- Model: `Qwen3-0.6B-Q4_K_M.gguf` (verify download source and SHA-256 before use)

Configure in `ai_service/.env`:
```env
AI_MODEL_PROVIDER=local
AI_DISABLE_RAG=0
LOCAL_LLM_BASE_URL=http://127.0.0.1:8088
LOCAL_LLM_MODEL_NAME=Qwen3-0.6B-Q4_K_M.gguf
LOCAL_LLM_MODEL_PATH=E:\models\Qwen3-0.6B-Q4_K_M.gguf
LOCAL_LLM_SERVER_EXE=E:\llama.cpp\llama-server.exe
```
Start AI service (starts/uses local model per config):
```powershell
cd <repo>\networking-fundamentals\ai_service
.\.venv\Scripts\Activate.ps1
python main.py
```
Health checks:
- `GET http://127.0.0.1:8088/health`
- `GET http://127.0.0.1:8090/health`

## 4) Local environment configuration
- `ai_service/.env.example` — AI service / local model settings.
- `backend/.env.example` — Functions/AI proxy settings (set `AI_SERVICE_URL`, `AI_SERVICE_TOKEN`).
- Mobile uses `--dart-define` for emulator host/project (`FIREBASE_EMULATOR_HOST`, default `127.0.0.1`).

Do not commit real secrets. Keep emulator/local config separate from release config. Do not bundle AI internal tokens into the mobile APK.

## 5) Flutter app
```powershell
cd <repo>\networking-fundamentals\mobile
flutter pub get
flutter run
```
For a physical Android device with host emulators, use ADB reverse as needed:
```powershell
adb reverse tcp:5001 tcp:5001
adb reverse tcp:8080 tcp:8080
adb reverse tcp:9099 tcp:9099
```
(Only reverse ports that are actually used.)

## 6) Release APK build
From `mobile/`:
```powershell
flutter build apk --release
```
If build output disk is low, build on a drive with space and copy the verified APK to the delivery path. Validate with:
```powershell
adb install -r <apk-path>
```

## 7) Media behavior / internet requirements
- Lesson SVGs and bundled photo assets are packaged in the app (`assets/media/`).
- YouTube videos are external embeds/links (not downloaded/redistributed). Video playback requires internet access and YouTube availability; an external fallback link is shown.
- Photo licenses/attribution are recorded in `backend/content/media/media-manifest.json` and `backend/content/media/ATTRIBUTION.md`.

## 8) Troubleshooting
- **AI returns fallback/unavailable**: confirm `llama-server` is running on 8088 and `ai_service` on 8090; check `/health` endpoints.
- **Mobile cannot reach backend on physical device**: set `FIREBASE_EMULATOR_HOST` to host-reachable IP or use `adb reverse` for emulator ports.
- **Firebase emulator errors**: ensure Firebase CLI is installed and ports 8080/9099/5001/4000 are free.
- **Disk space during Flutter build**: clean only regenerable build outputs (e.g. `mobile/build`) after preserving needed APK artifacts; do not delete user data/keystores/databases.
- **YouTube not playing**: verify device internet access; use the external fallback link.

## 9) Read-only checker
Run:
```powershell
powershell -ExecutionPolicy Bypass -File .\networking-fundamentals\scripts\check_project_extras.ps1
```
It reports presence/versions only; it makes no changes.