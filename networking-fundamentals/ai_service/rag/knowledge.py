from __future__ import annotations

import json
import re
from dataclasses import dataclass
from pathlib import Path
from typing import Any

from .db import Database, utc_now
from snapshot import canonical_json, sha256_text

_TOKEN_RE = re.compile(r"[\w\u0600-\u06FF]+", re.UNICODE)


def _normalize_fts_query(text: str, max_terms: int = 12) -> str:
    terms: list[str] = []
    seen: set[str] = set()
    for raw in _TOKEN_RE.findall(text.lower()):
        token = raw.strip("_")
        if len(token) < 2 or token in seen:
            continue
        seen.add(token)
        # Quote token for FTS safety.
        terms.append('"' + token.replace('"', '""') + '"')
        if len(terms) >= max_terms:
            break
    return " OR ".join(terms)


def chunk_text(text: str, max_chars: int = 900, overlap: int = 120) -> list[str]:
    clean = re.sub(r"\r\n?", "\n", text).strip()
    if not clean:
        return []
    paras = [p.strip() for p in re.split(r"\n\s*\n", clean) if p.strip()]
    chunks: list[str] = []
    current = ""
    for para in paras:
        if not current:
            current = para
            continue
        if len(current) + 2 + len(para) <= max_chars:
            current = current + "\n\n" + para
        else:
            chunks.append(current.strip())
            # overlap tail
            tail = current[-overlap:] if overlap > 0 and len(current) > overlap else ""
            current = (tail + "\n\n" + para).strip() if tail else para
    if current:
        chunks.append(current.strip())
    # hard split any oversized chunk
    final: list[str] = []
    for c in chunks:
        if len(c) <= max_chars:
            final.append(c)
            continue
        start = 0
        while start < len(c):
            end = min(len(c), start + max_chars)
            final.append(c[start:end].strip())
            if end >= len(c):
                break
            start = max(0, end - overlap)
    return [c for c in final if c]


@dataclass
class RetrievedChunk:
    chunk_id: str
    source_id: str
    source_type: str
    title: str
    language: str
    topic: str | None
    content: str
    score: float
    metadata: dict[str, Any]

    def as_citation(self) -> dict[str, Any]:
        md = self.metadata
        return {
            "sourceId": md.get("sourceRef") or self.source_id,
            "sourceType": self.source_type,
            "title": self.title,
            "courseId": md.get("courseId"),
            "lessonId": md.get("lessonId"),
            "sectionId": md.get("sectionId"),
            "language": self.language,
            "snippet": self.content[:280],
            "score": self.score,
            "metadata": md,
        }


class KnowledgeIndex:
    def __init__(self, db: Database) -> None:
        self.db = db

    def upsert_source(self, *, source_id: str, source_type: str, title: str, language: str, topic: str | None, content: str, metadata: dict[str, Any], approval_status: str = "approved") -> None:
        now = utc_now()
        content_hash = sha256_text(canonical_json({"source_id": source_id, "content": content, "metadata": metadata}))
        with self.db.session() as conn:
            conn.execute(
                """
                INSERT INTO knowledge_sources(source_id, source_type, title, language, topic, content, metadata_json, approval_status, content_hash, created_at, updated_at)
                VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
                ON CONFLICT(source_id) DO UPDATE SET
                    source_type=excluded.source_type,
                    title=excluded.title,
                    language=excluded.language,
                    topic=excluded.topic,
                    content=excluded.content,
                    metadata_json=excluded.metadata_json,
                    approval_status=excluded.approval_status,
                    content_hash=excluded.content_hash,
                    updated_at=excluded.updated_at
                """,
                (source_id, source_type, title, language, topic, content, json.dumps(metadata, ensure_ascii=False), approval_status, content_hash, now, now),
            )

    def replace_chunks(self, source_id: str, chunks: list[dict[str, Any]]) -> None:
        now = utc_now()
        with self.db.session() as conn:
            old = conn.execute("SELECT chunk_id FROM document_chunks WHERE source_id = ?", (source_id,)).fetchall()
            for row in old:
                conn.execute("DELETE FROM document_chunks_fts WHERE chunk_id = ?", (row["chunk_id"],))
            conn.execute("DELETE FROM document_chunks WHERE source_id = ?", (source_id,))
            for i, chunk in enumerate(chunks):
                conn.execute(
                    """
                    INSERT INTO document_chunks(chunk_id, source_id, source_type, title, language, topic, content, metadata_json, content_hash, ordinal, created_at, updated_at)
                    VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
                    """,
                    (
                        chunk["chunk_id"],
                        source_id,
                        chunk["source_type"],
                        chunk["title"],
                        chunk["language"],
                        chunk.get("topic"),
                        chunk["content"],
                        json.dumps(chunk.get("metadata") or {}, ensure_ascii=False),
                        chunk["content_hash"],
                        i,
                        now,
                        now,
                    ),
                )
                conn.execute(
                    """
                    INSERT INTO document_chunks_fts(chunk_id, source_id, source_type, title, topic, content, language, metadata_json)
                    VALUES (?, ?, ?, ?, ?, ?, ?, ?)
                    """,
                    (
                        chunk["chunk_id"],
                        source_id,
                        chunk["source_type"],
                        chunk["title"],
                        chunk.get("topic") or "",
                        chunk["content"],
                        chunk["language"],
                        json.dumps(chunk.get("metadata") or {}, ensure_ascii=False),
                    ),
                )

    def index_snapshot_sections(self, snapshot_doc: dict[str, Any]) -> int:
        count = 0
        for section in snapshot_doc.get("sections", []):
            source_id = str(section.get("aiSectionId") or "")
            if not source_id:
                continue
            lang = str(section.get("language") or "en")
            title = (section.get("lessonTitle") or {}).get(lang) or (section.get("lessonTitle") or {}).get("en") or source_id
            course_title = (section.get("courseTitle") or {}).get(lang) or (section.get("courseTitle") or {}).get("en")
            body = str(section.get("body") or "").strip()
            if not body:
                continue
            refs = section.get("sourceSectionRefs") or []
            source_type = "course_content" if str(section.get("courseId", "")).startswith("course-0") and str(section.get("courseId")) <= "course-06" else "general_reference"
            # Course 07 in our local merged snapshot is a curated general reference.
            if str(section.get("courseId")) == "course-07":
                source_type = "general_reference"
            meta = {
                "courseId": section.get("courseId"),
                "lessonId": section.get("lessonId"),
                "sectionId": (refs[0].split("#", 1)[1] if refs and "#" in refs[0] else None),
                "sourceRef": refs[0] if refs else source_id,
                "sourceSectionRefs": refs,
                "courseTitle": course_title,
                "lessonTitle": title,
                "contentVersion": section.get("contentVersion"),
                "approvalStatus": "approved",
            }
            full_text = f"{title}\n{course_title}\n{body}" if course_title else f"{title}\n{body}"
            self.upsert_source(
                source_id=source_id,
                source_type=source_type,
                title=f"{course_title} — {title}" if course_title else title,
                language=lang,
                topic=str(section.get("courseId") or ""),
                content=full_text,
                metadata=meta,
            )
            pieces = chunk_text(body, max_chars=900, overlap=120) or [body]
            chunks = []
            for idx, piece in enumerate(pieces):
                chunk_id = f"{source_id}::chunk-{idx+1:02d}"
                chunks.append({
                    "chunk_id": chunk_id,
                    "source_type": source_type,
                    "title": f"{course_title} — {title}" if course_title else title,
                    "language": lang,
                    "topic": str(section.get("courseId") or ""),
                    "content": piece,
                    "metadata": {**meta, "chunkIndex": idx + 1, "chunkCount": len(pieces)},
                    "content_hash": sha256_text(piece),
                })
            self.replace_chunks(source_id, chunks)
            count += 1
        return count

    def index_text_file(self, path: Path, *, source_type: str = "local_reference", language: str = "en", topic: str | None = None) -> int:
        text = path.read_text(encoding="utf-8").strip()
        if not text:
            return 0
        source_id = f"file:{path.name}"
        title = path.stem.replace("_", " ").replace("-", " ").strip().title()
        meta = {"path": str(path.name), "sourceRef": source_id, "approvalStatus": "local"}
        self.upsert_source(source_id=source_id, source_type=source_type, title=title, language=language, topic=topic, content=text, metadata=meta)
        pieces = chunk_text(text)
        chunks = []
        for idx, piece in enumerate(pieces):
            chunks.append({
                "chunk_id": f"{source_id}::chunk-{idx+1:02d}",
                "source_type": source_type,
                "title": title,
                "language": language,
                "topic": topic,
                "content": piece,
                "metadata": {**meta, "chunkIndex": idx + 1, "chunkCount": len(pieces)},
                "content_hash": sha256_text(piece),
            })
        self.replace_chunks(source_id, chunks)
        return 1

    def search(self, query: str, *, limit: int = 5, language: str | None = None) -> list[RetrievedChunk]:
        fts_query = _normalize_fts_query(query)
        if not fts_query:
            return []
        limit = max(1, min(int(limit), 10))
        sql = """
            SELECT
                c.chunk_id, c.source_id, c.source_type, c.title, c.language, c.topic, c.content, c.metadata_json,
                bm25(document_chunks_fts) AS rank
            FROM document_chunks_fts
            JOIN document_chunks c ON c.chunk_id = document_chunks_fts.chunk_id
            WHERE document_chunks_fts MATCH ?
        """
        params: list[Any] = [fts_query]
        if language:
            sql += " AND c.language = ?"
            params.append(language)
        sql += " ORDER BY rank ASC LIMIT ?"
        params.append(limit * 3)  # fetch extra for dedupe
        rows = self.db.query_all(sql, tuple(params))
        results: list[RetrievedChunk] = []
        seen: set[str] = set()
        for row in rows:
            meta = json.loads(row["metadata_json"] or "{}")
            dedupe_key = str(meta.get("sourceRef") or row["source_id"]) + "::" + row["content"][:120]
            if dedupe_key in seen:
                continue
            seen.add(dedupe_key)
            # bm25() returns smaller/negative for better matches; invert for display.
            score = float(-row["rank"]) if row["rank"] is not None else 0.0
            results.append(RetrievedChunk(
                chunk_id=row["chunk_id"],
                source_id=row["source_id"],
                source_type=row["source_type"],
                title=row["title"],
                language=row["language"],
                topic=row["topic"],
                content=row["content"],
                score=score,
                metadata=meta,
            ))
            if len(results) >= limit:
                break
        return results
