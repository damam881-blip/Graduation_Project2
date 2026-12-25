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