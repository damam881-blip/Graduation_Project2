#!/usr/bin/env python3
"""N5 approved Knowledge Unit ingestion and lightweight bilingual BM25 retrieval.

Pure Python standard-library implementation. It reads one frozen N5 KB release,
verifies its integrity, emits one retrieval chunk per approved section, and offers
language-aware BM25 ranking with lesson/course context as a score boost only.
"""
from __future__ import annotations

import argparse
import csv
import hashlib
import json
import math
import re
import sys
import unicodedata
from collections import Counter
from dataclasses import dataclass
from pathlib import Path
from typing import Any, Iterable

EXPECTED_UNITS = [
    "KU-NET-001", "KU-NET-002", "KU-NET-003", "KU-IP-001", "KU-SUBNET-001"
]
EXPECTED_POLICY = {
    "corpus": "shared_networking_kb",
    "lessonContext": "boost_only",
    "hardFilterByCurrentLesson": False,
}
ARABIC_DIACRITICS = re.compile(r"[\u0610-\u061A\u064B-\u065F\u0670\u06D6-\u06ED]")
TOKEN_RE = re.compile(
    r"(?:\d{1,3}(?:\.\d{1,3}){3}(?:/\d{1,2})?)"
    r"|(?:[a-z0-9]+(?:[./:+-][a-z0-9]+)*)"
    r"|(?:[\u0600-\u06FF]+)",
    re.IGNORECASE,
)
ARABIC_DIGITS = str.maketrans("٠١٢٣٤٥٦٧٨٩", "0123456789")
ARABIC_NORMALIZATION = str.maketrans({
    "أ": "ا", "إ": "ا", "آ": "ا", "ٱ": "ا", "ى": "ي", "ـ": "",
})
EN_STOPWORDS = set("""
a an the is are was were be been being and or but if then that this these those
to of in on at for from by with as it its do does did what which who how why
where when can could should would must may might into across over under between
about after before during
""".split())
AR_STOPWORDS = set("""
في من على عن الى ان هذا هذه ذلك تلك هو هي هم هن ما ماذا كيف لماذا متى اين
الذي التي الذين عند مع بين بعد قبل عبر كل بعض او ثم كما قد لا لم لن يجب يمكن
""".split())


def canonical_json_sha256(value: dict[str, Any]) -> str:
    body = {k: v for k, v in value.items() if k != "checksum"}
    raw = json.dumps(body, ensure_ascii=False, sort_keys=True, separators=(",", ":")).encode("utf-8")
    return hashlib.sha256(raw).hexdigest()


def file_sha256(path: Path) -> str:
    h = hashlib.sha256()
    with path.open("rb") as handle:
        for block in iter(lambda: handle.read(1024 * 1024), b""):
            h.update(block)
    return h.hexdigest()


def read_jsonl(path: Path) -> list[dict[str, Any]]:
    rows: list[dict[str, Any]] = []
    for line_no, raw in enumerate(path.read_text(encoding="utf-8").splitlines(), 1):
        if not raw.strip():
            continue
        try:
            row = json.loads(raw)
        except json.JSONDecodeError as exc:
            raise ValueError(f"Invalid JSONL at {path.name}:{line_no}: {exc}") from exc
        if not isinstance(row, dict):
            raise ValueError(f"Expected object at {path.name}:{line_no}")
        rows.append(row)
    return rows


def verify_release_checksums(release_dir: Path) -> dict[str, str]:
    checksum_file = release_dir / "SHA256SUMS.txt"
    if not checksum_file.is_file():
        raise FileNotFoundError(f"Missing release checksum manifest: {checksum_file}")
    verified: dict[str, str] = {}
    for line_no, raw in enumerate(checksum_file.read_text(encoding="utf-8").splitlines(), 1):
        line = raw.strip()
        if not line:
            continue
        parts = line.split(None, 1)
        if len(parts) != 2:
            raise ValueError(f"Malformed SHA256SUMS line {line_no}")
        expected, filename = parts[0].lower(), parts[1].strip().lstrip("* ")
        path = release_dir / filename
        if not path.is_file():
            raise FileNotFoundError(f"Release file listed in SHA256SUMS is missing: {filename}")
        actual = file_sha256(path)
        if actual != expected:
            raise ValueError(f"SHA-256 mismatch for {filename}: expected {expected}, got {actual}")
        verified[filename] = actual
    if not verified:
        raise ValueError("No checksums were verified")
    return verified


def _source_id(ref: Any) -> str:
    if isinstance(ref, str):
        return ref
    if isinstance(ref, dict) and isinstance(ref.get("sourceId"), str):
        return ref["sourceId"]
    raise ValueError(f"Unsupported source reference shape: {ref!r}")


@dataclass
class LoadedRelease:
    release_dir: Path
    manifest: dict[str, Any]
    registry: dict[str, dict[str, str]]
    records: dict[str, list[dict[str, Any]]]
    verified_files: dict[str, str]


def load_release(release_dir: str | Path, verify_checksums: bool = True) -> LoadedRelease:
    root = Path(release_dir).resolve()
    if not root.is_dir():
        raise FileNotFoundError(f"Release directory does not exist: {root}")
    verified = verify_release_checksums(root) if verify_checksums else {}
    manifest_path = root / "N5-KB-RELEASE-MANIFEST_v1.0.0.json"
    manifest = json.loads(manifest_path.read_text(encoding="utf-8"))
    if manifest.get("releaseStatus") != "frozen" or manifest.get("approvalStatus") != "approved":
        raise ValueError("Only an approved, frozen Knowledge Base release can be ingested")
    if manifest.get("retrievalPolicy") != EXPECTED_POLICY:
        raise ValueError("Release retrieval policy does not match the N5 shared-corpus contract")
    if manifest.get("productionExportPerformed") is not False:
        raise ValueError("Unexpected production export state in frozen release manifest")
    if manifest.get("n3AiSectionsExporterModified") is not False:
        raise ValueError("N3 AI Sections exporter must remain unchanged")
    if manifest.get("assessmentBoundary") is None or "No quizzes" not in manifest["assessmentBoundary"]:
        raise ValueError("Missing explicit assessment boundary")

    with (root / "N5-KB-SOURCE-REGISTRY_v7_frozen.csv").open(encoding="utf-8-sig", newline="") as handle:
        registry_rows = list(csv.DictReader(handle))
    registry: dict[str, dict[str, str]] = {}
    for row in registry_rows:
        sid = row.get("source_id", "").strip()
        if not sid or sid in registry:
            raise ValueError(f"Missing or duplicate source_id in frozen registry: {sid!r}")
        registry[sid] = row
    if len(registry) != manifest.get("sourceRegistryRows"):
        raise ValueError("Source registry row count does not match frozen manifest")

    records = {
        "en": read_jsonl(root / "N5-KB-BATCH-01_EN_approved_v1.0.0.jsonl"),
        "ar": read_jsonl(root / "N5-KB-BATCH-01_AR_approved_v1.0.0.jsonl"),
    }
    if len(records["en"]) != manifest.get("englishRecordCount") or len(records["ar"]) != manifest.get("arabicRecordCount"):
        raise ValueError("Bilingual record count does not match frozen manifest")
    for lang in ("en", "ar"):
        units = records[lang]
        if [row.get("unitId") for row in units] != EXPECTED_UNITS:
            raise ValueError(f"Unexpected unit order/content in {lang} release")
        seen_sections: set[tuple[str, str]] = set()
        for row in units:
            if row.get("language") != lang:
                raise ValueError(f"Language field mismatch for {row.get('unitId')}")
            if row.get("unitVersion") != 2 or type(row.get("unitVersion")) is not int:
                raise ValueError(f"unitVersion must be integer 2 for {row.get('unitId')}/{lang}")
            if row.get("contentStatus") != "approved" or row.get("approvalStatus") != "approved":
                raise ValueError(f"Unapproved unit found: {row.get('unitId')}/{lang}")
            if row.get("schemaVersion") != manifest.get("schemaVersion"):
                raise ValueError(f"schemaVersion mismatch for {row.get('unitId')}/{lang}")
            if row.get("retrievalPolicy") != EXPECTED_POLICY:
                raise ValueError(f"Retrieval policy mismatch for {row.get('unitId')}/{lang}")
            if canonical_json_sha256(row) != row.get("checksum"):
                raise ValueError(f"Record checksum mismatch for {row.get('unitId')}/{lang}")
            for ref in row.get("sourceRefs", []):
                sid = _source_id(ref)
                if sid not in registry:
                    raise ValueError(f"Unknown unit source reference {sid} in {row.get('unitId')}")
                if registry[sid].get("review_status", "").lower().startswith("pending") or registry[sid].get("review_status", "").lower().startswith("restricted"):
                    raise ValueError(f"Non-approved source reference {sid} in {row.get('unitId')}")
            if not isinstance(row.get("sections"), list) or not row["sections"]:
                raise ValueError(f"Unit has no sections: {row.get('unitId')}")
            for section in row["sections"]:
                section_id = section.get("sectionId")
                marker = (row["unitId"], section_id)
                if not section_id or marker in seen_sections:
                    raise ValueError(f"Missing or duplicate section ID: {marker}")
                seen_sections.add(marker)
                if not section.get("heading") or not section.get("body"):
                    raise ValueError(f"Section missing heading/body: {marker}")
                refs = section.get("sourceRefs", [])
                if not refs:
                    raise ValueError(f"Section has no source references: {marker}")
                for ref in refs:
                    sid = _source_id(ref)
                    if sid not in registry:
                        raise ValueError(f"Unknown section source reference {sid} in {marker}")
                    status = registry[sid].get("review_status", "").lower()
                    if status.startswith("pending") or status.startswith("restricted"):
                        raise ValueError(f"Non-approved section source {sid} in {marker}")
            blob = json.dumps(row, ensure_ascii=False).lower()
            for forbidden in ("correctoptionid", "correctanswer", "quizbank", "checkpoint", "bankanswers", "gradingpayload"):
                if forbidden in blob:
                    raise ValueError(f"Assessment leakage marker {forbidden} in {row.get('unitId')}")
    en_ids = [(r["unitId"], [s["sectionId"] for s in r["sections"]]) for r in records["en"]]
    ar_ids = [(r["unitId"], [s["sectionId"] for s in r["sections"]]) for r in records["ar"]]
    if en_ids != ar_ids:
        raise ValueError("Bilingual unit/section parity failed")
    return LoadedRelease(root, manifest, registry, records, verified)


def normalize_text(text: str) -> str:
    text = unicodedata.normalize("NFKC", text).casefold().translate(ARABIC_DIGITS)
    text = ARABIC_DIACRITICS.sub("", text)
    text = text.translate(ARABIC_NORMALIZATION)
    return text


def tokenize(text: str) -> list[str]:
    """Normalize English/Arabic text and remove high-frequency function words.

    This is deliberately light normalization, not stemming. Technical tokens
    such as TCP/IP, 10.20.30.77/26, /31, MAC, and VLAN remain intact.
    """
    normalized = normalize_text(text)
    tokens = TOKEN_RE.findall(normalized)
    return [
        token for token in tokens
        if token and token not in EN_STOPWORDS and token not in AR_STOPWORDS
    ]


def _expand_refs(refs: Iterable[Any], registry: dict[str, dict[str, str]]) -> list[dict[str, str]]:
    expanded = []
    for ref in refs:
        sid = _source_id(ref)
        row = registry[sid]
        expanded.append({
            "sourceId": sid,
            "title": row.get("title_or_scope", ""),
            "authority": row.get("authority", ""),
            "canonicalUrl": row.get("canonical_url", ""),
            "relevantScope": row.get("planned_use", ""),
            "reviewStatus": row.get("review_status", ""),
        })
    return expanded


def build_chunks(release: LoadedRelease) -> list[dict[str, Any]]:
    chunks: list[dict[str, Any]] = []
    for lang in ("en", "ar"):
        for unit in release.records[lang]:
            unit_ref_expanded = _expand_refs(unit.get("sourceRefs", []), release.registry)
            boosts = unit.get("courseContextBoosts", [])
            for section in unit["sections"]:
                refs = _expand_refs(section.get("sourceRefs", []), release.registry)
                # Unit summary is preserved in chunk metadata, but excluded from the
                # lexical section text because it is duplicated across every section.
                searchable = "\n".join([
                    unit.get("domain", ""), unit.get("topic", ""), unit.get("title", ""),
                    section.get("heading", ""),
                    section.get("body", ""), " ".join(section.get("keywords", [])),
                ])
                chunks.append({
                    "chunkId": f"{unit['unitId']}:{section['sectionId']}:{lang}",
                    "releaseId": release.manifest["releaseId"],
                    "knowledgeBaseVersion": release.manifest["knowledgeBaseVersion"],
                    "schemaVersion": unit["schemaVersion"],
                    "unitId": unit["unitId"],
                    "unitVersion": unit["unitVersion"],
                    "language": lang,
                    "domain": unit.get("domain", ""),
                    "topic": unit.get("topic", ""),
                    "level": unit.get("level", ""),
                    "unitTitle": unit.get("title", ""),
                    "unitSummary": unit.get("summary", ""),
                    "sectionId": section["sectionId"],
                    "heading": section["heading"],
                    "body": section["body"],
                    "keywords": list(section.get("keywords", [])),
                    "sourceRefs": refs,
                    "unitSourceRefs": unit_ref_expanded,
                    "courseContextBoosts": boosts,
                    "relatedUnitIds": list(unit.get("relatedUnitIds", [])),
                    "retrievalPolicy": unit["retrievalPolicy"],
                    "approvalStatus": unit["approvalStatus"],
                    "searchText": searchable,
                })
    ids = [c["chunkId"] for c in chunks]
    if len(ids) != len(set(ids)):
        raise ValueError("Duplicate chunk IDs generated by adapter")
    return chunks


def write_jsonl(path: Path, rows: Iterable[dict[str, Any]]) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    with path.open("w", encoding="utf-8", newline="\n") as handle:
        for row in rows:
            handle.write(json.dumps(row, ensure_ascii=False, sort_keys=True) + "\n")


class BM25Index:
    """Small, serializable BM25 index. No third-party runtime dependency."""
    def __init__(self, chunks: list[dict[str, Any]], k1: float = 1.5, b: float = 0.75):
        if not chunks:
            raise ValueError("Cannot index an empty chunk collection")
        if k1 <= 0 or not 0 <= b <= 1:
            raise ValueError("BM25 parameters require k1 > 0 and 0 <= b <= 1")
        self.chunks = chunks
        self.k1 = float(k1)
        self.b = float(b)
        self.tokens = [tokenize(c["searchText"]) for c in chunks]
        self.term_freqs = [Counter(doc) for doc in self.tokens]
        self.doc_lengths = [len(doc) for doc in self.tokens]
        self.avgdl = sum(self.doc_lengths) / len(self.doc_lengths)
        self.df: Counter[str] = Counter()
        for tf in self.term_freqs:
            self.df.update(tf.keys())
        self.idf = {
            term: math.log(1.0 + (len(chunks) - freq + 0.5) / (freq + 0.5))
            for term, freq in self.df.items()
        }

    def _context_boost(self, chunk: dict[str, Any], course_id: str | None, lesson_id: str | None,
                       course_boost: float, lesson_boost: float) -> tuple[float, list[str]]:
        boost, reasons = 0.0, []
        for item in chunk.get("courseContextBoosts", []):
            if lesson_id and lesson_id in item.get("lessonIds", []):
                boost += lesson_boost
                reasons.append("lesson_context_boost")
            elif course_id and course_id == item.get("courseId"):
                boost += course_boost
                reasons.append("course_context_boost")
        return boost, reasons

    def search(self, query: str, *, language: str | None = None, top_k: int = 5,
               course_id: str | None = None, lesson_id: str | None = None,
               course_boost: float = 0.5, lesson_boost: float = 1.0,
               min_score: float = 0.0) -> list[dict[str, Any]]:
        if top_k < 1:
            raise ValueError("top_k must be at least 1")
        if language is None:
            language = "ar" if re.search(r"[\u0600-\u06FF]", query) else "en"
        if language not in ("en", "ar"):
            raise ValueError("language must be 'en' or 'ar'")
        q_tokens = list(dict.fromkeys(tokenize(query)))
        if not q_tokens:
            return []
        scored: list[dict[str, Any]] = []
        for index, chunk in enumerate(self.chunks):
            # Language selection is independent of lesson/course context. There is
            # deliberately no current-lesson hard filter.
            if chunk["language"] != language:
                continue
            raw_score = 0.0
            dl = self.doc_lengths[index]
            for term in q_tokens:
                tf = self.term_freqs[index].get(term, 0)
                if not tf:
                    continue
                idf = self.idf.get(term, 0.0)
                denom = tf + self.k1 * (1.0 - self.b + self.b * dl / self.avgdl)
                raw_score += idf * (tf * (self.k1 + 1.0)) / denom
            if raw_score <= 0:
                continue
            boost, reasons = self._context_boost(chunk, course_id, lesson_id, course_boost, lesson_boost)
            final_score = raw_score + boost
            if final_score < min_score:
                continue
            matched = [term for term in q_tokens if self.term_freqs[index].get(term, 0)]
            result = {k: v for k, v in chunk.items() if k != "searchText"}
            result.update({
                "score": round(final_score, 6),
                "bm25Score": round(raw_score, 6),
                "contextBoost": round(boost, 6),
                "contextBoostReasons": reasons,
                "matchedQueryTerms": matched,
            })
            scored.append(result)
        scored.sort(key=lambda item: (-item["score"], -item["bm25Score"], item["chunkId"]))
        return scored[:top_k]

    def to_json(self) -> dict[str, Any]:
        return {
            "indexFormat": "n5-bm25-index.v2",
            "releaseId": self.chunks[0]["releaseId"],
            "knowledgeBaseVersion": self.chunks[0]["knowledgeBaseVersion"],
            "languagePolicy": "query-language-first; no cross-language mixing in v2",
            "lessonContextPolicy": "boost_only; never filters candidate chunks",
            "bm25": {"k1": self.k1, "b": self.b, "documentCount": len(self.chunks), "averageDocumentLength": self.avgdl},
            "chunks": self.chunks,
            "tokenizedDocuments": self.tokens,
        }

    def save(self, path: Path) -> None:
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(json.dumps(self.to_json(), ensure_ascii=False, sort_keys=True), encoding="utf-8")

    @classmethod
    def from_json(cls, path: str | Path) -> "BM25Index":
        payload = json.loads(Path(path).read_text(encoding="utf-8"))
        if payload.get("indexFormat") != "n5-bm25-index.v2":
            raise ValueError("Unsupported BM25 index format")
        instance = cls(payload["chunks"], payload["bm25"]["k1"], payload["bm25"]["b"])
        # Re-tokenize using the current tokenizer, instead of trusting serialized token data.
        return instance


def build_artifacts(release_dir: Path, output_dir: Path) -> dict[str, Any]:
    release = load_release(release_dir)
    chunks = build_chunks(release)
    output_dir.mkdir(parents=True, exist_ok=True)
    chunks_path = output_dir / "N5-KB-BATCH-01_CHUNKS_ENGINE_v2.0.0.jsonl"
    write_jsonl(chunks_path, chunks)
    index = BM25Index(chunks)
    index_path = output_dir / "N5-KB-BATCH-01_BM25_INDEX_ENGINE_v2.0.0.json"
    index.save(index_path)
    metadata = {
        "artifactVersion": "2.0.0",
        "releaseId": release.manifest["releaseId"],
        "knowledgeBaseVersion": release.manifest["knowledgeBaseVersion"],
        "sourceReleaseStatus": "frozen",
        "chunkCount": len(chunks),
        "chunksByLanguage": {
            "en": sum(c["language"] == "en" for c in chunks),
            "ar": sum(c["language"] == "ar" for c in chunks),
        },
        "unitCount": len(EXPECTED_UNITS),
        "sourceRegistryCount": len(release.registry),
        "sourceFilesVerified": release.verified_files,
        "retrievalPolicy": EXPECTED_POLICY,
        "languagePolicy": "query-language-first; separate language ranking; no cross-language mixing in v1",
        "courseLessonContext": "additive score boost only; never candidate filtering",
        "bm25": {"k1": index.k1, "b": index.b, "averageDocumentLength": round(index.avgdl, 4)},
        "n3AiSectionsExporterModified": False,
        "productionExportPerformed": False,
        "notes": [
            "Index is local and derived only from approved frozen release 1.0.0.",
            "One retrieval chunk is generated per approved unit section and language.",
            "Source metadata is expanded from the frozen source registry and retained per chunk.",
            "Language matching is query-language-first; cross-language fallback is not enabled in v1.",
            "Lesson/course context only adds score; chunks from other lessons remain eligible.",
            "This index is an N5-02E local artifact, not an N3 aiSections export or production Firestore write."
        ],
    }
    meta_path = output_dir / "N5-KB-BATCH-01_INGESTION_MANIFEST_ENGINE_v2.0.0.json"
    meta_path.write_text(json.dumps(metadata, ensure_ascii=False, indent=2, sort_keys=True), encoding="utf-8")
    sums = []
    for path in (chunks_path, index_path, meta_path):
        sums.append(f"{file_sha256(path)}  {path.name}")
    (output_dir / "SHA256SUMS.txt").write_text("\n".join(sums) + "\n", encoding="utf-8")
    return metadata


def main() -> int:
    parser = argparse.ArgumentParser(description="Build N5 frozen KB chunks and local BM25 index")
    parser.add_argument("--release-dir", required=True, help="Folder containing frozen N5 KB release 1.0.0")
    parser.add_argument("--output-dir", required=True, help="Output folder for chunks and BM25 index")
    parser.add_argument("--query", help="Optional smoke-test query after build")
    parser.add_argument("--language", choices=("en", "ar"))
    parser.add_argument("--course-id")
    parser.add_argument("--lesson-id")
    args = parser.parse_args()
    meta = build_artifacts(Path(args.release_dir), Path(args.output_dir))
    print(json.dumps(meta, ensure_ascii=False, indent=2))
    if args.query:
        release = load_release(args.release_dir)
        index = BM25Index(build_chunks(release))
        print("\nTOP RESULTS:")
        for result in index.search(args.query, language=args.language, course_id=args.course_id,
                                   lesson_id=args.lesson_id, top_k=5):
            print(json.dumps({k: result[k] for k in (
                "chunkId", "unitId", "sectionId", "language", "score",
                "bm25Score", "contextBoost", "sourceRefs", "matchedQueryTerms"
            )}, ensure_ascii=False))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
