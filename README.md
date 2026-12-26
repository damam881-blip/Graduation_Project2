# Graduation Project 2 — Networking Fundamentals

This repository contains the complete Networking Fundamentals graduation project (Flutter mobile app + Firebase emulator backend + local Python AI/RAG service with optional Qwen3/llama.cpp).

## Quick start (Windows, physical Android phone)

> Full instructions: [`networking-fundamentals/RUN_LOCAL.md`](networking-fundamentals/RUN_LOCAL.md)

```powershell
git clone https://github.com/damam881-blip/Graduation_Project2.git
cd Graduation_Project2
powershell -ExecutionPolicy Bypass -File .\networking-fundamentals\scripts\setup-local.ps1
powershell -ExecutionPolicy Bypass -File .\networking-fundamentals\scripts\run-local.ps1
```

`setup-local.ps1` checks prerequisites, installs deps, prepares local config, and bootstraps local data. `run-local.ps1` starts the local stack (Firebase emulators + AI service + optional local LLM) and prints the Flutter/ADB commands for a physical Android device.

## What’s included
- `networking-fundamentals/mobile/` — Flutter app (lessons, quizzes, progress, AI Tutor).
- `networking-fundamentals/backend/` — Firebase Auth/Firestore/Functions emulator backend and content (v004).
- `networking-fundamentals/ai_service/` — FastAPI local AI/RAG service (SQLite + FTS5, local Qwen3 via llama.cpp with fallback behavior).
- `networking-fundamentals/scripts/` — setup/run/verify helper scripts.

## Notes
- The GGUF model and llama.cpp binary are **not** committed. The setup guide explains how to provide/download them.
- YouTube videos are external links/embeds and require internet access.
- The final release target is a Windows laptop + physical Android phone over USB (no Android Studio required).