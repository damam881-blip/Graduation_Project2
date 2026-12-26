"""Manual local benchmark for the AI service / optional llama.cpp model.

Run from ai_service with the venv/python that has deps installed:
  python scripts/benchmark_local_llm.py

It measures deterministic RAG path always. If LOCAL_LLM_URL is reachable,
it also measures one real LLM-backed generation.
"""
from __future__ import annotations

import json
import os
import sys
import time
import tracemalloc
from pathlib import Path

import psutil

SERVICE_ROOT = Path(__file__).resolve().parents[1]
if str(SERVICE_ROOT) not in sys.path:
    sys.path.insert(0, str(SERVICE_ROOT))

from rag.llm import LlamaCppServerAdapter, DeterministicFallbackAdapter  # noqa: E402
from rag.service import RagConfig, RagService  # noqa: E402


def mb(n: int) -> float:
    return round(n / 1024 / 1024, 2)


def main() -> None:
    root = Path(__file__).resolve().parents[1]
    snap = root / ".local" / "ai-sections-v004.json"
    db = root / "data" / "bench_ai_tutor.db"
    db.parent.mkdir(parents=True, exist_ok=True)
    for ext in ["", "-wal", "-shm"]:
        p = Path(str(db) + ext)
        if p.exists():
            p.unlink()

    proc = psutil.Process(os.getpid())
    print(json.dumps({"idle_rss_mb": mb(proc.memory_info().rss), "system_available_mb": mb(psutil.virtual_memory().available)}, ensure_ascii=False))

    # Deterministic path
    cfg = RagConfig(
        db_path=db,
        snapshot_path=snap,
        required_content_version="v004",
        knowledge_dir=root / "reference",
        curated_dir=root / "knowledge_sources" / "networking",
    )
    svc = RagService(cfg, adapter=DeterministicFallbackAdapter())
    tracemalloc.start()
    t0 = time.perf_counter(); svc.initialize(); t1 = time.perf_counter()
    _, peak = tracemalloc.get_traced_memory()
    for q, lang in [("What is a LAN?", "en"), ("ما هو DNS؟", "ar")]:
        t2 = time.perf_counter(); r = svc.answer_question(user_uid="bench", question=q, language=lang); t3 = time.perf_counter()
        print(json.dumps({"mode": "deterministic", "q": q, "lang": lang, "ms": round((t3-t2)*1000,1), "grounded": r["grounded"], "model": r["model"], "citations": len(r["citations"]), "rss_mb": mb(proc.memory_info().rss)}, ensure_ascii=False))
    print(json.dumps({"mode": "deterministic", "init_ms": round((t1-t0)*1000,1), "py_peak_mb": mb(peak), "rss_mb": mb(proc.memory_info().rss)}, ensure_ascii=False))

    # Optional real LLM path
    llm = LlamaCppServerAdapter()
    print(json.dumps({"llm_available": llm.is_available(), "llm_url": llm.base_url, "llm_model": llm.model}, ensure_ascii=False))
    if llm.is_available():
        db2 = root / "data" / "bench_ai_tutor_llm.db"
        for ext in ["", "-wal", "-shm"]:
            p = Path(str(db2) + ext)
            if p.exists():
                p.unlink()
        svc2 = RagService(
            RagConfig(
                db_path=db2,
                snapshot_path=snap,
                required_content_version="v004",
                knowledge_dir=root / "reference",
                curated_dir=root / "knowledge_sources" / "networking",
            ),
            adapter=llm,
        )
        t0 = time.perf_counter(); svc2.initialize(); t1 = time.perf_counter()
        for q, lang in [("What is a LAN?", "en"), ("ما هو DNS؟", "ar")]:
            t2 = time.perf_counter(); r = svc2.answer_question(user_uid="bench", question=q, language=lang); t3 = time.perf_counter()
            print(json.dumps({"mode": "llm", "q": q, "lang": lang, "ms": round((t3-t2)*1000,1), "grounded": r["grounded"], "model": r["model"], "citations": len(r["citations"]), "warning": r.get("warning"), "answer_preview": r["answer"][:160], "rss_mb": mb(proc.memory_info().rss)}, ensure_ascii=False))
        print(json.dumps({"mode": "llm", "init_ms": round((t1-t0)*1000,1), "rss_mb": mb(proc.memory_info().rss)}, ensure_ascii=False))


if __name__ == "__main__":
    main()
