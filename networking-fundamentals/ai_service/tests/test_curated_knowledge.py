from __future__ import annotations

import hashlib
import json
from pathlib import Path

import pytest

from rag.db import Database
from rag.knowledge import KnowledgeIndex, normalize_arabic
from rag.service import RagService

SERVICE_ROOT = Path(__file__).resolve().parents[1]
KB_ROOT = SERVICE_ROOT / "knowledge_sources" / "networking"


@pytest.fixture(scope="module")
def indexed(tmp_path_factory: pytest.TempPathFactory) -> tuple[Database, KnowledgeIndex]:
    db = Database(tmp_path_factory.mktemp("curated") / "curated.db")
    db.migrate()
    index = KnowledgeIndex(db)
    assert index.index_glossary(KB_ROOT / "glossary.json") == 175
    assert index.index_curated_knowledge_dir(KB_ROOT) == 157
    return db, index


def test_manifest_and_checksums_cover_22_domains():
    manifest = json.loads((KB_ROOT / "sources_manifest.json").read_text(encoding="utf-8"))
    assert manifest["domainCount"] == 22
    assert len(manifest["domains"]) == 22
    assert [domain["order"] for domain in manifest["domains"]] == list(range(1, 23))

    checksum_lines = [
        line.strip().split()
        for line in (KB_ROOT / "checksums.sha256").read_text(encoding="utf-8").splitlines()
        if line.strip()
    ]
    expected_extra = {"glossary.json", "sources_manifest.json", "sources_registry.json"}
    assert len(checksum_lines) == 22 + len(expected_extra)
    by_name = {name: digest for digest, name in checksum_lines}
    for domain in manifest["domains"]:
        path = KB_ROOT / domain["file"]
        digest = hashlib.sha256(path.read_bytes()).hexdigest()
        assert digest == domain["sha256"]
        assert by_name[domain["file"]] == digest
    for name in expected_extra:
        digest = hashlib.sha256((KB_ROOT / name).read_bytes()).hexdigest()
        assert by_name[name] == digest

    glossary_path = KB_ROOT / "glossary.json"
    glossary_digest = hashlib.sha256(glossary_path.read_bytes()).hexdigest()
    assert manifest["bilingualGlossary"]["sha256"] == glossary_digest


def test_curated_sections_keep_section_level_source_refs(indexed):
    db, _ = indexed
    source_id = "kb:01_networking_fundamentals#network-sizes-pan-lan-man-wan"
    rows = db.query_all(
        "SELECT source_type, metadata_json FROM knowledge_sources WHERE source_id = ?",
        (source_id,),
    )
    assert len(rows) == 1
    assert rows[0]["source_type"] == "curated_reference"
    metadata = json.loads(rows[0]["metadata_json"])
    assert metadata["sourceRef"] == source_id
    assert metadata["domainId"] == "01_networking_fundamentals"
    assert metadata["sectionTitle"] == "Network sizes: PAN, LAN, MAN, WAN"
    assert metadata["sourceRefs"] == ["netacad-home", "microsoft-learn-home"]

    chunks = db.query_all(
        "SELECT source_id, source_type FROM document_chunks WHERE source_id = ?",
        (source_id,),
    )
    assert chunks
    assert all(row["source_type"] == "curated_reference" for row in chunks)


def test_arabic_glossary_expansion_and_domain_prior(indexed):
    _, index = indexed
    terms, domains = index._glossary_match("ما الفرق بين المبدل والموجه؟")
    assert "router" in terms
    assert "switch" in terms
    assert "04_network_devices" in domains

    # Arabic alef/hamza variants normalize to the same retrieval token.
    assert normalize_arabic("أهداف") == normalize_arabic("اهداف")

    results = index.search("ما الفرق بين المبدل والموجه؟", limit=4)
    assert results
    assert results[0].metadata["domainId"] == "04_network_devices"
    assert results[0].metadata["sourceRef"].startswith("kb:04_network_devices#")
    assert results[0].as_citation()["sourceId"] == results[0].metadata["sourceRef"]


def test_rag_service_arabic_retrieval_includes_cross_language_curated_sections(indexed):
    _, index = indexed
    service = RagService.__new__(RagService)
    service.index = index
    results = service._retrieve("ما الفرق بين المبدل والموجه؟", "ar", limit=4)
    assert results
    assert any(result.metadata.get("domainId") == "04_network_devices" for result in results)
    assert all(result.metadata.get("sourceRef") for result in results)


def test_curated_retrieval_returns_cited_section_text(indexed):
    _, index = indexed
    results = index.search("How many usable hosts are in a /27 subnet?", limit=4)
    assert results
    expected_domains = {result.metadata.get("domainId") for result in results}
    assert "09_subnetting" in expected_domains
    assert all(result.source_type == "curated_reference" for result in results)
    assert all(result.metadata.get("sourceRef") for result in results)


def test_retrieval_eval_corpus_and_report_cover_all_domains():
    corpus = json.loads((SERVICE_ROOT / "eval" / "retrieval_queries.json").read_text(encoding="utf-8"))
    queries = corpus["queries"]
    assert len(queries) == 88
    assert len({query["id"] for query in queries}) == 88
    domains = {query["domainId"] for query in queries}
    assert len(domains) == 22

    per_domain_lang: dict[tuple[str, str], int] = {}
    for query in queries:
        key = (query["domainId"], query["language"])
        per_domain_lang[key] = per_domain_lang.get(key, 0) + 1
        assert query["expectedKeywords"]
    for domain in domains:
        assert per_domain_lang[(domain, "en")] == 2
        assert per_domain_lang[(domain, "ar")] == 2

    report = json.loads((SERVICE_ROOT / "eval" / "retrieval_report.json").read_text(encoding="utf-8"))
    assert report["overall"]["count"] == 88
    assert report["byLanguage"]["en"]["count"] == 44
    assert report["byLanguage"]["ar"]["count"] == 44
    assert report["knowledgeBase"]["domains"] == 22
    assert set(report["byDomain"]) == domains
    assert report["failureCount"] == len(report["failures"])
    assert {row["id"] for row in report["queries"]} == {query["id"] for query in queries}
