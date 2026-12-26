# RUN_LOCAL.md - Local AI tutor service (SQLite/FTS5 RAG + optional Qwen3)

Last executed verification: **2026-12-26** on branch
`feature/local-rag-sqlite` (all work uncommitted). Local-only, CPU-only;
no hosted or paid inference is used.

Run these PowerShell commands from:

```powershell
cd E:\gp2-local-rag-sqlite\networking-fundamentals\ai_service
```

## 1. Inputs and knowledge base

- Runtime snapshot: `ai_service\.local\ai-sections-v004.json` (git-ignored,
  generated from the published emulator `v004` content; the AI service rejects
  tampering or any version other than `v004`).
- Curated knowledge base: `knowledge_sources\networking\` (git-managed):
  - 22 English domain Markdown files (`01_networking_fundamentals.md` ...
    `22_iot_edge_converged.md`) with section-level citations.
  - `glossary.json`: 175 English-Arabic entries used for query expansion
    (Arabic questions are expanded to English retrieval terms + domain prior).
  - `sources_registry.json` (53 declared public sources),
    `source_verification.json` (live fetch evidence; 52/53 reachable,
    `cisa-home` returned HTTP 403 and is recorded as unreachable),
    `sources_manifest.json` and `checksums.sha256` (reproducible SHA-256).
- Only text is indexed into SQLite/FTS5. Lesson SVG files stay under
  `backend\content\media\` and are served as files; no binary media is stored
  in SQLite or Firestore.
- Exact indexing status from the retrieval evaluation: 175 glossary entries,
  157 curated learner sections (the manifest declares 179 sections including
  the 22 per-domain "Source references" bibliographic headings, which are not
  indexed as learner sections), 173 curated chunks.

To re-verify source reachability and rebuild the manifest/checksums after a
knowledge edit:

```powershell
python -X utf8 scripts\verify_knowledge_sources.py
python -X utf8 scripts\build_knowledge_manifest.py
```

## 2. Optional local Qwen3 server (CPU-only, port 8088)

Use the model/server already present on this laptop. Do not download another
model or start a second server on port 8088.

```powershell
cd D:\LocalAI\llama.cpp
.\llama-server.exe `
  --model D:\LocalAI\models\Qwen3-0.6B-Q4_K_M.gguf `
  --host 127.0.0.1 --port 8088 `
  --ctx-size 2048 --threads 2 --threads-batch 2 `
  --batch-size 128 --ubatch-size 128 `
  --n-gpu-layers 0 --jinja
```

`--n-gpu-layers 0` keeps all layers on CPU. In another PowerShell window:

```powershell
Invoke-RestMethod http://127.0.0.1:8088/health
# Observed: status=ok
```

If port 8088 is already listening, reuse that server; do not start a duplicate.
When the server is not running/unreachable, `RagService` keeps its
deterministic grounded fallback (`grounded-retrieval-fallback`) and still
returns citations from SQLite/FTS5 retrieval.

## 3. Run the AI service (port 8090)

```powershell
cd E:\gp2-local-rag-sqlite\networking-fundamentals\ai_service
$env:AI_REQUIRED_CONTENT_VERSION = "v004"
$env:AI_CONTENT_FILE = ".local/ai-sections-v004.json"
$env:AI_INTERNAL_TOKEN = "local-dev-internal-token"
$env:AI_DB_PATH = "data/ai_tutor.db"
$env:AI_KNOWLEDGE_DIR = "reference"
$env:AI_CURATED_KNOWLEDGE_DIR = "knowledge_sources/networking"
$env:LOCAL_LLM_URL = "http://127.0.0.1:8088"
$env:LOCAL_LLM_MODEL = "Qwen3-0.6B-Q4_K_M.gguf"
$env:LOCAL_LLM_TIMEOUT_SECONDS = "60"
$env:LOCAL_LLM_MAX_TOKENS = "256"
$env:LOCAL_LLM_TEMPERATURE = "0.7"
$env:AI_MIN_EVIDENCE_SCORE = "0.0"
python -m uvicorn main:app --host 127.0.0.1 --port 8090
```

The Qwen3 adapter sends `temperature=0.7`, `top_p=0.8`, `top_k=20`,
`min_p=0`, `presence_penalty=1.5`, `max_tokens` from
`LOCAL_LLM_MAX_TOKENS`, and `chat_template_kwargs={"enable_thinking": False}`.
Direct-baseline mode (`generate_direct`) uses the same settings but sends no
retrieved context.

Check health:

```powershell
Invoke-RestMethod http://127.0.0.1:8090/health/ready
```

The service binds to `127.0.0.1` only. Flutter never calls it directly; the
Functions emulator proxy `POST /invokeAi` forwards with `X-Internal-Token`,
requires a student Bearer token, blocks calls during an active quiz attempt,
and applies its own timeout/rate limits. See `..\.env.example` and
`..\RUN_LOCAL.md`.

## 4. Verification and evaluation (executed 2026-12-26)

### 4.1 Tests

```powershell
python -m pytest tests -q
```

Observed result: **59 passed** in 25.95s (including
`tests\test_curated_knowledge.py`, `tests\test_llm_adapter.py`,
`tests\test_rag_sqlite.py`, `tests\test_service.py`).

Legacy 200-case deterministic corpus baseline (also executed):

```powershell
python evaluate.py
```

Observed: 200 cases passed, 0 failed (grounded rate 53.5%), all 8 HTTP
contract checks passed, exit 0. The report was regenerated at
`eval\report.json`; its 20-answer human-audit sample remains `pending`.

Focused suites executed while developing the fixes:

```powershell
python -m pytest tests\test_curated_knowledge.py tests\test_rag_sqlite.py tests\test_llm_adapter.py -q
# 23 passed
```

### 4.2 Retrieval evaluation (88 bilingual queries, 22 domains)

```powershell
python -X utf8 scripts\evaluate_retrieval.py
```

Observed (written to `eval\retrieval_report.json`, generated
`2026-12-26T01:22:41Z`):

| Split | Queries | domain@1 | domain@4 | evidence@1 | evidence@4 |
|---|---:|---:|---:|---:|---:|
| Overall | 88 | 89.77% | 100% | 87.50% | 100% |
| English | 44 | 90.91% | 100% | 86.36% | 100% |
| Arabic | 44 | 88.64% | 100% | 88.64% | 100% |

9 queries are listed in `failures` for human review (top-1 domain/keyword
mismatches); every query had the expected domain and keyword evidence within
the top 4. Keywords are hand-written lexical checks, not semantic grading.

### 4.3 Real Qwen3 direct-vs-RAG evaluation (16 bilingual concept pairs)

```powershell
python -X utf8 scripts\evaluate_direct_vs_rag.py `
  --base-url http://127.0.0.1:8088 `
  --model Qwen3-0.6B-Q4_K_M.gguf
```

Observed result (written to `eval\direct_vs_rag_report.json`, generated
`2026-12-26T01:58:12Z`; 16 bilingual concept pairs = 32 queries per mode =
64 real Qwen3 calls, exit 0):

| Split | Queries per mode | Direct key-point coverage | RAG key-point coverage | Delta | Direct full match | RAG full match | Direct mean latency | RAG mean latency |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| Overall | 32 | 39.58% | 73.44% | +33.86pp | 21.88% | 56.25% | 2.62s | 12.527s |
| English | 16 | 52.60% | 91.67% | +39.07pp | 31.25% | 81.25% | 2.418s | 5.977s |
| Arabic | 16 | 26.56% | 55.21% | +28.65pp | 12.5% | 31.25% | 2.824s | 19.077s |

All 32 direct responses and all 32 RAG responses were produced by the real
local Qwen3 model (`qwenResponseCount = 32/32`, no deterministic fallback).
All 32 RAG responses were grounded, had citations, and cited the expected
domain (`citationPresentCount = 32/32`, `citationDomainMatchCount = 32/32`;
16/16 English and 16/16 Arabic).

Important honest caveats: the 0.6B CPU model produces weak or garbled Arabic
answers even when the retrieved citations are correct (for example one direct
Arabic response was not predominantly Arabic, so `expectedScriptCount` was
15/16 for direct Arabic), and lexical key-point matching can undercount or
overcount paraphrases. Raw direct answers, RAG answers, structured citations,
key-point matches, latency, model names, and script statistics are saved in
`eval\direct_vs_rag_report.json` for human review. These scores are lexical
indicators, not expert semantic grading.

### 4.4 Deterministic/local benchmark

```powershell
$env:LOCAL_LLM_MODEL = "Qwen3-0.6B-Q4_K_M.gguf"
python -X utf8 scripts\benchmark_local_llm.py
```

Observed (2026-12-26, CPU-only, alongside the single port-8088 server):
- Deterministic fallback: initialization 19.1-22.9s (includes SQLite/FTS5
  indexing of the snapshot + curated knowledge base), `What is a LAN?` EN
  198ms, Arabic DNS query 313ms, 4 citations each, grounded true, RSS ~28MB.
- Local Qwen3 (`llm_model=Qwen3-0.6B-Q4_K_M.gguf`): `What is a LAN?` EN
  5.91s, Arabic DNS query 10.06s, 4 citations each, grounded true, no warning,
  RSS ~32MB. Python process peak traced memory 1.54MB; idle RSS ~23MB.
- System available memory during the run was only ~0.5-0.6GB, so timings are
  from this constrained laptop and are not a concurrency benchmark.

The benchmark fixed its own script bugs on 2026-12-26 (literal escaped
docstring quotes and missing `sys.path` setup for direct `python scripts\...`
execution) before producing these numbers.

## 5. Stop and verify ports are released

Press `Ctrl+C` in the `llama-server` and uvicorn terminals, then run:

```powershell
Get-NetTCPConnection -LocalPort 8088,8090 -State Listen -ErrorAction SilentlyContinue
```

No rows means both listeners are closed. If an old server process remains,
stop only the process you started and confirm port 8088 is closed.

## 6. Known limitations

- Scores in both evaluations are lexical indicators; raw outputs are kept for
  human review, and the earlier `eval\report.json` human-audit status remains
  pending.
- The local model is a 0.6B 4-bit CPU model; Arabic answers can contain
  grammar/terminology errors even when the retrieved context is correct.
- No verified/licensed external video exists; published video count is 0.
  The lesson reader has no video player and renders fallback text.
- No physical Android re-verification or laptop+emulator+phone concurrency
  benchmark was performed on 2026-12-26.
