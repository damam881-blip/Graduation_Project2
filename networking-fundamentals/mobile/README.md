# networking_fundamentals (Flutter mobile app)

Bilingual English/Arabic Flutter client for the local `networking-fundamentals`
MVP. It talks only to the Firebase Emulators (Auth, Firestore, Functions) and
never calls the Python AI service directly; AI tutor requests go through the
authenticated Functions `invokeAi` proxy.

## What the app includes

- Auth, guest access, profile, and learning-path screens with existing
  Firebase SDK APIs, rate limits, quiz blocking/auth, and local persistence.
- Welcome screen with language switch (English/Arabic RTL) and responsive
  layout covered by `test/welcome_flow_test.dart` at widths
  320/360/375/393/412 dp in both languages (overflow fix preserved).
- Lesson reader renders inline Markdown (`flutter_markdown_plus`) and local SVG
  diagrams (`flutter_svg`) from the published `v004` content. All 12 lessons
  have one original SVG diagram. There is no video player; any video section
  renders its bilingual fallback text, covered with a synthetic widget test.
- Grounded AI tutor chat UI backed by the Functions proxy and local
  SQLite/FTS5 + optional Qwen3 AI service.

## Run and verify (PowerShell)

Use the full stack instructions in `..\RUN_LOCAL.md` and
`..\ai_service\RUN_LOCAL.md`. From this directory:

```powershell
flutter pub get
flutter analyze
flutter test
```

Focused Welcome Screen regression check:

```powershell
flutter test test\welcome_flow_test.dart
```

To run on a connected device, pass the emulator host and asset server URL as
`--dart-define` values as documented in `..\RUN_LOCAL.md` (use the current
laptop IP or `127.0.0.1` with `adb reverse` and
`FIREBASE_EMULATOR_AUTOMATIC_HOST_MAPPING=false`).

## Notes and limitations

- Do not ship the local cleartext HTTP emulator settings to production.
- Physical Android re-verification was not repeated during the 2026-12-26
  branch update; widget/unit tests and `flutter analyze` are the executed
  evidence. See the top-level `RUN_LOCAL.md` for the earlier physical baseline.
