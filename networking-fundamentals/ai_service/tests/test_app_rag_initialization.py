"""Regression tests for application startup and optional RAG initialization.

These tests exercise the real FastAPI app factory with temporary snapshot and
SQLite paths so the normal startup path cannot silently fall back to the legacy
deterministic knowledge base.
"""

from __future__ import annotations

import json
import sqlite3
from pathlib import Path

from fastapi.testclient import TestClient

import main
from rag.llm import LlamaCppServerAdapter
from snapshot import (
    MODEL_NAME,
    SNAPSHOT_FORMAT_VERSION,
    STATE_VERIFIED,
    compute_section_checksum,
    compute_snapshot_checksum,
)
from tutor import load_sections

TOKEN = "test-internal-token"
HEADERS = {"X-Internal-Token": TOKEN}
REQUIRED_VERSION = "v004"
SERVICE_ROOT = Path(__file__).resolve().parents[1]
CURATED_DIR = SERVICE_ROOT / "knowledge_sources" / "networking"


def _write_snapshot(path: Path) -> Path:
    section = {
        "aiSectionId": "ai-c01-l01-001",
        "contentVersion": "v004",
        "courseId": "course-01",
        "courseTitle": {"en": "Networking Fundamentals", "ar": "أساسيات الشبكات"},
        "lessonId": "lesson-01-01",
        "lessonTitle": {"en": "What is a Network?", "ar": "ما هي الشبكة؟"},
        "language": "en",
        "body": (
            "A network connects devices so they can exchange data. "
            "A LAN is a local network."
        ),
        "sourceRef": "lesson-01-01#sections",
        "sourceSectionRefs": ["lesson-01-01#sec-01"],
        "order": 1,
        "approved": True,
        "sourceChecksum": "1" * 64,
    }
    section_ar = {
        **section,
        "aiSectionId": "ai-c01-l01-002",
        "language": "ar",
        "body": (
            "تربط الشبكة الأجهزة لتبادل البيانات. "
            "الشبكة المحلية LAN تغطي مساحة صغيرة."
        ),
        "sourceChecksum": "2" * 64,
        "order": 2,
    }
    section["checksum"] = compute_section_checksum(section)
    section_ar["checksum"] = compute_section_checksum(section_ar)
    document = {
        "snapshotFormatVersion": SNAPSHOT_FORMAT_VERSION,
        "contentVersion": "v004",
        "model": MODEL_NAME,
        "sectionCount": 2,
        "sections": [section, section_ar],
    }
    document["snapshotChecksum"] = compute_snapshot_checksum(document)
    path.write_text(json.dumps(document, ensure_ascii=False), encoding="utf-8")
    return path


def _configure_rag_env(
    monkeypatch,
    tmp_path: Path,
    db_path: Path,
    *,
    disable_rag: bool = False,
) -> None:
    # Never touch the real service database or reference files during tests.
    monkeypatch.setenv("AI_DB_PATH", str(db_path))
    empty_knowledge = tmp_path / "empty_knowledge"
    empty_knowledge.mkdir(exist_ok=True)
    monkeypatch.setenv("AI_KNOWLEDGE_DIR", str(empty_knowledge))
    monkeypatch.setenv("AI_CURATED_KNOWLEDGE_DIR", str(CURATED_DIR))
    monkeypatch.delenv("AI_DISABLE_RAG", raising=False)
    if disable_rag:
        monkeypatch.setenv("AI_DISABLE_RAG", "1")
    # Keep the test independent of whether a local llama.cpp server happens
    # to be running on port 8088.
    monkeypatch.setattr(LlamaCppServerAdapter, "is_available", lambda self: False)


def _expected_curated_counts() -> tuple[set[str], int]:
    manifest = json.loads(
        (CURATED_DIR / "sources_manifest.json").read_text(encoding="utf-8")
    )
    domains = {str(domain["domainId"]) for domain in manifest["domains"]}
    learner_sections = sum(
        1
        for domain in manifest["domains"]
        for section in domain["sections"]
        if str(section["title"]).lower() != "source references"
    )
    return domains, learner_sections


def test_normal_startup_initializes_rag_and_configured_sqlite_database(
    tmp_path: Path, monkeypatch
) -> None:
    snapshot = _write_snapshot(tmp_path / "ai-sections-v004.json")
    db_path = tmp_path / "nested" / "configured" / "ai_tutor.db"
    _configure_rag_env(monkeypatch, tmp_path, db_path)

    client = TestClient(
        main.create_app(
            internal_token=TOKEN,
            required_version=REQUIRED_VERSION,
            content_file=snapshot,
        )
    )

    ready = client.get("/health/ready")
    assert ready.status_code == 200, ready.text
    body = ready.json()
    assert body["ready"] is True
    assert body["ragEnabled"] is True
    assert body["ragError"] is None
    assert body["contentVersion"] == "v004"
    assert body["snapshotValidation"] == STATE_VERIFIED
    assert body["model"] == "grounded-retrieval-fallback"

    expected_domains, expected_curated_sections = _expected_curated_counts()
    assert expected_curated_sections > 0
    # 2 snapshot sections + 1 glossary source + curated learner sections.
    assert body["indexedSources"] == 2 + 1 + expected_curated_sections

    assert db_path.is_file()
    connection = sqlite3.connect(db_path)
    try:
        tables = {
            row[0]
            for row in connection.execute(
                "SELECT name FROM sqlite_master WHERE type IN ('table', 'view')"
            )
        }
        assert {
            "schema_migrations",
            "chat_sessions",
            "chat_messages",
            "message_sources",
            "knowledge_sources",
            "document_chunks",
            "document_chunks_fts",
        } <= tables

        migrations = connection.execute(
            "SELECT version, name FROM schema_migrations"
        ).fetchall()
        assert migrations == [(1, "initial_rag_schema")]

        snapshot_row = connection.execute(
            "SELECT COUNT(*) FROM knowledge_sources WHERE source_id = ?",
            ("ai-c01-l01-001",),
        ).fetchone()
        assert snapshot_row[0] == 1

        curated_topics = {
            row[0]
            for row in connection.execute(
                "SELECT DISTINCT topic FROM knowledge_sources "
                "WHERE source_type = 'curated_reference'"
            )
        }
        curated_count = connection.execute(
            "SELECT COUNT(*) FROM knowledge_sources "
            "WHERE source_type = 'curated_reference'"
        ).fetchone()[0]
        assert curated_topics == expected_domains
        assert curated_count == expected_curated_sections

        glossary_count = connection.execute(
            "SELECT COUNT(*) FROM knowledge_sources WHERE source_id = 'kb:glossary'"
        ).fetchone()[0]
        assert glossary_count == 1

        assert connection.execute(
            "SELECT COUNT(*) FROM document_chunks"
        ).fetchone()[0] > 0
        assert connection.execute(
            "SELECT COUNT(*) FROM document_chunks_fts"
        ).fetchone()[0] > 0
    finally:
        connection.close()

    chat = client.post(
        "/v1/chat",
        headers=HEADERS,
        json={"question": "What is a LAN?", "language": "en"},
    )
    assert chat.status_code == 200, chat.text
    chat_body = chat.json()
    assert chat_body["grounded"] is True
    assert chat_body["citations"]
    assert chat_body["model"] == "grounded-retrieval-fallback"

    # The chat turn was persisted into the configured database, not elsewhere.
    connection = sqlite3.connect(db_path)
    try:
        assert connection.execute(
            "SELECT COUNT(*) FROM chat_messages"
        ).fetchone()[0] == 2
    finally:
        connection.close()


def test_injected_knowledge_base_preserves_existing_behavior(
    tmp_path: Path, monkeypatch
) -> None:
    snapshot = _write_snapshot(tmp_path / "ai-sections-v004.json")
    document, sections = load_sections(snapshot, REQUIRED_VERSION)
    from tutor import KnowledgeBase

    injected = KnowledgeBase(
        document.content_version,
        sections,
        snapshot_checksum=document.snapshot_checksum,
    )
    db_path = tmp_path / "injected.db"
    _configure_rag_env(monkeypatch, tmp_path, db_path)

    client = TestClient(
        main.create_app(
            knowledge_base=injected,
            internal_token=TOKEN,
            required_version=REQUIRED_VERSION,
            content_file=snapshot,
        )
    )

    ready = client.get("/health/ready")
    assert ready.status_code == 200
    body = ready.json()
    assert body["ready"] is True
    assert body["ragEnabled"] is False
    assert body["indexedSources"] == 0
    assert body["ragError"] is None
    assert body["model"] == MODEL_NAME
    assert not db_path.exists()


def test_ai_disable_rag_keeps_rag_disabled_without_creating_database(
    tmp_path: Path, monkeypatch
) -> None:
    snapshot = _write_snapshot(tmp_path / "ai-sections-v004.json")
    db_path = tmp_path / "disabled.db"
    _configure_rag_env(monkeypatch, tmp_path, db_path, disable_rag=True)

    client = TestClient(
        main.create_app(
            internal_token=TOKEN,
            required_version=REQUIRED_VERSION,
            content_file=snapshot,
        )
    )

    ready = client.get("/health/ready")
    assert ready.status_code == 200
    body = ready.json()
    assert body["ready"] is True
    assert body["ragEnabled"] is False
    assert body["indexedSources"] == 0
    assert body["ragError"] is None
    assert body["model"] == MODEL_NAME
    assert not db_path.exists()


def test_rag_initialization_failure_keeps_fallback_and_reports_error(
    tmp_path: Path, monkeypatch
) -> None:
    snapshot = _write_snapshot(tmp_path / "ai-sections-v004.json")
    # A directory at the configured database path makes sqlite3 fail when
    # RagService.initialize() attempts migrations.
    db_path = tmp_path / "ai_tutor.db"
    db_path.mkdir()
    _configure_rag_env(monkeypatch, tmp_path, db_path)

    client = TestClient(
        main.create_app(
            internal_token=TOKEN,
            required_version=REQUIRED_VERSION,
            content_file=snapshot,
        )
    )

    ready = client.get("/health/ready")
    assert ready.status_code == 200
    body = ready.json()
    assert body["ready"] is True
    assert body["ragEnabled"] is False
    assert body["indexedSources"] == 0
    assert isinstance(body["ragError"], str)
    assert body["ragError"].strip()
    assert body["model"] == MODEL_NAME

    chat = client.post(
        "/v1/chat",
        headers=HEADERS,
        json={"question": "What is a LAN?", "language": "en"},
    )
    assert chat.status_code == 200, chat.text
    chat_body = chat.json()
    assert chat_body["grounded"] is True
    assert chat_body["model"] == MODEL_NAME
    assert chat_body["citations"]
