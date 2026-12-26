from __future__ import annotations

import json
from pathlib import Path

from fastapi.testclient import TestClient

import main
from rag.db import Database
from rag.knowledge import KnowledgeIndex
from rag.llm import DeterministicFallbackAdapter
from rag.service import RagConfig, RagService


def _snapshot(path: Path) -> Path:
    section = {
        "aiSectionId": "ai-c01-l01-001",
        "contentVersion": "v004",
        "courseId": "course-01",
        "courseTitle": {"en": "Networking Fundamentals", "ar": "أساسيات الشبكات"},
        "lessonId": "lesson-01-01",
        "lessonTitle": {"en": "What is a Network?", "ar": "ما هي الشبكة؟"},
        "language": "en",
        "body": "A network connects devices so they can exchange data. A LAN is a local network.",
        "sourceRef": "lesson-01-01#sections",
        "sourceSectionRefs": ["lesson-01-01#sec-01"],
        "order": 1,
        "approved": True,
        "sourceChecksum": "0" * 64,
    }
    section_ar = {**section, "aiSectionId": "ai-c01-l01-002", "language": "ar", "body": "تربط الشبكة الأجهزة لتبادل البيانات. الشبكة المحلية LAN تغطي مساحة صغيرة."}
    # compute checksums using project helpers
    from snapshot import compute_section_checksum, compute_snapshot_checksum, SNAPSHOT_FORMAT_VERSION, MODEL_NAME
    section["sourceChecksum"] = "1" * 64
    section_ar["sourceChecksum"] = "2" * 64
    section["checksum"] = compute_section_checksum(section)
    section_ar["checksum"] = compute_section_checksum(section_ar)
    doc = {
        "snapshotFormatVersion": SNAPSHOT_FORMAT_VERSION,
        "contentVersion": "v004",
        "model": MODEL_NAME,
        "sectionCount": 2,
        "sections": [section, section_ar],
    }
    doc["snapshotChecksum"] = compute_snapshot_checksum(doc)
    path.write_text(json.dumps(doc, ensure_ascii=False), encoding="utf-8")
    return path


def test_db_migration_and_chat_persistence(tmp_path: Path):
    db = Database(tmp_path / "ai_tutor.db")
    db.migrate()
    db.migrate()  # idempotent
    svc = RagService(RagConfig(db_path=tmp_path / "ai_tutor.db", snapshot_path=_snapshot(tmp_path / "snap.json")), adapter=DeterministicFallbackAdapter())
    svc.initialize()
    out = svc.answer_question(user_uid="u1", question="What is a LAN?", language="en")
    assert out["sessionId"]
    assert out["grounded"] is True
    sessions = svc.store.list_sessions("u1")
    assert len(sessions) == 1
    messages = svc.store.list_messages("u1", out["sessionId"])
    assert [m["role"] for m in messages] == ["user", "assistant"]
    assert messages[1]["sources"]


def test_user_isolation(tmp_path: Path):
    db = Database(tmp_path / "ai_tutor.db")
    db.migrate()
    svc = RagService(RagConfig(db_path=tmp_path / "ai_tutor.db", snapshot_path=_snapshot(tmp_path / "snap.json")), adapter=DeterministicFallbackAdapter())
    svc.initialize()
    out = svc.answer_question(user_uid="u1", question="What is a LAN?", language="en")
    assert svc.store.get_session("u2", out["sessionId"]) is None
    assert svc.store.list_messages("u2", out["sessionId"]) == []


def test_delete_session(tmp_path: Path):
    svc = RagService(RagConfig(db_path=tmp_path / "ai_tutor.db", snapshot_path=_snapshot(tmp_path / "snap.json")), adapter=DeterministicFallbackAdapter())
    svc.initialize()
    out = svc.answer_question(user_uid="u1", question="What is a LAN?", language="en")
    assert svc.store.delete_session("u1", out["sessionId"]) is True
    assert svc.store.get_session("u1", out["sessionId"]) is None


def test_fts_search_returns_relevant_chunk(tmp_path: Path):
    db = Database(tmp_path / "ai_tutor.db")
    db.migrate()
    idx = KnowledgeIndex(db)
    idx.upsert_source(source_id="s1", source_type="local_reference", title="VPN", language="en", topic="security", content="A VPN creates an encrypted tunnel.", metadata={"sourceRef": "ref#1"})
    idx.replace_chunks("s1", [{"chunk_id":"s1::1","source_type":"local_reference","title":"VPN","language":"en","topic":"security","content":"A VPN creates an encrypted tunnel over the internet.","metadata":{"sourceRef":"ref#1"},"content_hash":"h"}])
    results = idx.search("encrypted tunnel VPN", limit=3)
    assert results
    assert results[0].source_id == "s1"

class _FakeLLM:
    name = "fake-llm"

    def __init__(self, text="Answer from model."):
        self.text = text
        self.calls = []

    def is_available(self):
        return True

    def generate(self, *, question, context, language, history):
        self.calls.append({"question": question, "context": context, "language": language, "history": history})
        from rag.llm import GenerationResult
        return GenerationResult(text=self.text, model=self.name, grounded=False, used_fallback=False)


def test_llm_path_uses_retrieval_citations_and_not_model_citations(tmp_path: Path):
    svc = RagService(RagConfig(db_path=tmp_path / "ai_tutor.db", snapshot_path=_snapshot(tmp_path / "snap.json")), adapter=_FakeLLM("Model answer"))
    svc.initialize()
    out = svc.answer_question(user_uid="u1", question="What is a LAN?", language="en")
    assert out["model"] == "fake-llm"
    assert out["grounded"] is True
    assert out["citations"]
    # citations come from retrieval metadata
    assert all(c["sourceId"] for c in out["citations"])
    assert all(c.get("courseId") == "course-01" for c in out["citations"])
    # model saw context
    assert svc.adapter.calls and "Retrieved context" not in svc.adapter.calls[0]["context"]  # raw context passed
    assert "A network connects devices" in svc.adapter.calls[0]["context"]


def test_llm_path_returns_unsupported_when_no_relevant_evidence(tmp_path: Path):
    svc = RagService(RagConfig(db_path=tmp_path / "ai_tutor.db", snapshot_path=_snapshot(tmp_path / "snap.json")), adapter=_FakeLLM("Should not be used"))
    svc.initialize()
    out = svc.answer_question(user_uid="u1", question="quantum blockchain gardening", language="en")
    assert out["grounded"] is False
    assert out["citations"] == []
    assert "could not find enough relevant local knowledge" in out["answer"].lower()
    # model must not be called when evidence is insufficient
    assert svc.adapter.calls == []


def test_delete_session_cascades_messages_and_sources(tmp_path: Path):
    svc = RagService(RagConfig(db_path=tmp_path / "ai_tutor.db", snapshot_path=_snapshot(tmp_path / "snap.json")), adapter=DeterministicFallbackAdapter())
    svc.initialize()
    out = svc.answer_question(user_uid="u1", question="What is a LAN?", language="en")
    sid = out["sessionId"]
    # sources exist
    rows = svc.db.query_all("SELECT id FROM message_sources WHERE session_id = ? AND user_uid = ?", (sid, "u1"))
    assert rows
    assert svc.store.delete_session("u1", sid) is True
    assert svc.db.query_all("SELECT id FROM chat_messages WHERE session_id = ?", (sid,)) == []
    assert svc.db.query_all("SELECT id FROM message_sources WHERE session_id = ?", (sid,)) == []


def test_deterministic_fallback_uses_indexed_local_reference_sources(tmp_path: Path):
    # Use a snapshot with unrelated content so snapshot-only KB won't answer the question.
    snap = _snapshot(tmp_path / "snap.json")
    ref_dir = tmp_path / "ref"
    ref_dir.mkdir()
    (ref_dir / "tcp_udp.md").write_text(
        "# TCP vs UDP\n"
        "TCP provides reliable, ordered delivery with retransmission and acknowledgments. "
        "UDP is connectionless and does not guarantee delivery or retransmission.\n",
        encoding="utf-8",
    )
    svc = RagService(
        RagConfig(db_path=tmp_path / "ai_tutor.db", snapshot_path=snap, knowledge_dir=ref_dir),
        adapter=DeterministicFallbackAdapter(),
    )
    svc.initialize()
    out = svc.answer_question(user_uid="u1", question="Does UDP guarantee delivery or retransmission?", language="en")
    assert out["grounded"] is True
    assert out["citations"]
    # Citation should come from the indexed local reference file, not invented.
    source_ids = {c["sourceId"] for c in out["citations"]}
    assert any("tcp_udp" in str(s).lower() or "file:" in str(s).lower() for s in source_ids)
    assert "UDP" in out["answer"] or "udp" in out["answer"].lower()
