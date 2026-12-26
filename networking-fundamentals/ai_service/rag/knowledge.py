from __future__ import annotations

import json
import re
from dataclasses import dataclass
from pathlib import Path
from typing import Any

from .db import Database, utc_now
from snapshot import canonical_json, sha256_text

_TOKEN_RE = re.compile(r"[^\W_]+", re.UNICODE)
_ARABIC_DIACRITICS_RE = re.compile(r"[\u0610-\u061A\u064B-\u065F\u0670\u06D6-\u06ED\u0640]")
_ARABIC_NORMALIZE = str.maketrans({
    "أ": "ا", "إ": "ا", "آ": "ا", "ٱ": "ا", "ى": "ي", "ئ": "ي", "ؤ": "و", "ة": "ه",
})

# Very small, explicit stopword lists. They are applied only to retrieval
# queries, never to the indexed educational content, so phrases in the corpus
# remain intact while common question words cannot manufacture false evidence.
_EN_STOPWORDS = {
    "a", "an", "the", "is", "are", "was", "were", "be", "been", "being",
    "am", "do", "does", "did", "done", "what", "which", "who", "whom", "whose",
    "when", "where", "why", "how", "of", "to", "in", "on", "for", "with", "and",
    "or", "but", "if", "then", "than", "that", "this", "these", "those", "it",
    "its", "by", "as", "at", "from", "about", "into", "over", "after", "before",
    "under", "between", "can", "could", "should", "would", "will", "shall", "may",
    "might", "must", "i", "you", "he", "she", "we", "they", "me", "him", "her",
    "us", "them", "my", "your", "his", "our", "their", "please", "explain",
    "difference", "compare", "describe", "define", "list", "give", "tell",
    "work", "works", "working", "used", "use", "using", "one", "two", "also",
    "not", "no", "yes", "more", "most", "some", "any", "all", "each", "other",
    "such", "only", "own", "same", "so", "too", "very", "just", "now", "there",
    "here", "have", "has", "had", "having", "vs", "versus", "best", "way",
    "does", "mean", "means", "called", "type", "types", "kind", "kinds",
}
_AR_STOPWORDS = {
    "ما", "هي", "هو", "هل", "بين", "مع", "او", "ثم", "لماذا", "كيف", "ماذا",
    "التي", "الذي", "هذا", "هذه", "تلك", "ذلك", "يتم", "يمكن", "شرح", "وضح",
    "اذكر", "قارن", "الفرق", "هناك", "عن", "في", "من", "الي", "على", "الى",
    "و", "ف", "ثم", "انه", "ان", "انها", "مثل", "حول", "عند", "عندما", "اي",
    "أي", "ما هو", "ما هي", "كيف يعمل", "كم", "لم", "لن", "لا", "نعم", "هي",
    "هما", "هم", "هن", "نحن", "انا", "انت", "التي", "اللذين", "اللتين",
}


def normalize_arabic(text: str) -> str:
    text = _ARABIC_DIACRITICS_RE.sub("", text)
    return text.translate(_ARABIC_NORMALIZE)


def _normalize_token(token: str) -> str:
    token = token.lower()
    if re.search(r"[\u0600-\u06FF]", token):
        return normalize_arabic(token)
    return token


_AR_STOPWORDS_NORMALIZED = {normalize_arabic(word) for word in _AR_STOPWORDS}


def _is_stopword(token: str) -> bool:
    return token in _EN_STOPWORDS or token in _AR_STOPWORDS or token in _AR_STOPWORDS_NORMALIZED


def _content_tokens(text: str) -> list[str]:
    tokens: list[str] = []
    seen: set[str] = set()
    for raw in _TOKEN_RE.findall(text):
        token = _normalize_token(raw.strip("_"))
        if len(token) < 2 or _is_stopword(token) or token in seen:
            continue
        seen.add(token)
        tokens.append(token)
    return tokens


def _token_variants(token: str) -> list[str]:
    """Light query-only variants: English plurals, Arabic attached conjunctions.

    These variants are only used to build retrieval/glossary queries; indexed
    content is never modified.
    """
    variants = [token]
    if token.isascii() and token.isalpha() and len(token) > 3:
        if token.endswith("ies"):
            variants.append(token[:-3] + "y")
        if token.endswith("es"):
            variants.append(token[:-2])
        if token.endswith("s"):
            variants.append(token[:-1])
    if not token.isascii() and len(token) >= 4 and token[0] in "وف":
        remainder = token[1:]
        if len(remainder) >= 3 and remainder.startswith("ال"):
            variants.append(remainder)
    return variants


def _alias_token_sequences(alias: str) -> list[str]:
    return [_normalize_token(token) for token in _TOKEN_RE.findall(alias) if token]


def _normalize_fts_query(text: str, max_terms: int = 24) -> str:
    terms: list[str] = []
    seen: set[str] = set()
    for token in _content_tokens(text):
        for variant in _token_variants(token):
            if len(variant) < 2 or variant in seen:
                continue
            seen.add(variant)
            # Quote token for FTS safety.
            terms.append('"' + variant.replace('"', '""') + '"')
            if len(terms) >= max_terms:
                return " OR ".join(terms)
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
        self._glossary_entries: list[dict[str, Any]] = []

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

    # ------------------------------------------------------------------
    # Bilingual glossary and curated knowledge pack
    # ------------------------------------------------------------------
    def load_glossary(self, path: Path) -> int:
        data = json.loads(path.read_text(encoding="utf-8"))
        entries = data.get("entries") if isinstance(data, dict) else data
        if not isinstance(entries, list):
            raise ValueError("glossary must contain an entries list")
        self._glossary_entries = [entry for entry in entries if isinstance(entry, dict)]
        return len(self._glossary_entries)

    def index_glossary(self, path: Path) -> int:
        count = self.load_glossary(path)
        data = json.loads(path.read_text(encoding="utf-8"))
        entries = data.get("entries", []) if isinstance(data, dict) else data
        lines: list[str] = []
        for entry in entries:
            if not isinstance(entry, dict):
                continue
            en = str(entry.get("en") or "").strip()
            ar = str(entry.get("ar") or "").strip()
            aliases_en = ", ".join(str(a) for a in entry.get("aliasesEn") or [])
            aliases_ar = ", ".join(str(a) for a in entry.get("aliasesAr") or [])
            lines.append(
                f"{en} — {ar}\nEnglish aliases: {aliases_en}\nArabic aliases: {aliases_ar}\nDomain: {entry.get('domain')}"
            )
        source_id = "kb:glossary"
        metadata = {
            "sourceRef": "glossary.json",
            "path": "knowledge_sources/networking/glossary.json",
            "approvalStatus": "curated_original",
            "entryCount": count,
            "bilingual": True,
        }
        content = "\n\n".join(lines)
        self.upsert_source(
            source_id=source_id,
            source_type="glossary",
            title="Bilingual Networking Glossary (English–Arabic)",
            language="ar",
            topic="glossary",
            content=content,
            metadata=metadata,
            approval_status="curated_original",
        )
        pieces = chunk_text(content, max_chars=900, overlap=100) or [content]
        chunks = []
        for idx, piece in enumerate(pieces):
            chunks.append({
                "chunk_id": f"{source_id}::chunk-{idx+1:03d}",
                "source_type": "glossary",
                "title": "Bilingual Networking Glossary (English–Arabic)",
                "language": "ar",
                "topic": "glossary",
                "content": piece,
                "metadata": {**metadata, "chunkIndex": idx + 1, "chunkCount": len(pieces)},
                "content_hash": sha256_text(piece),
            })
        self.replace_chunks(source_id, chunks)
        return count

    def index_curated_knowledge_dir(self, kb_root: Path) -> int:
        """Indexes the 22-domain Markdown pack at section level.

        Each `##` section becomes its own citable source (`kb:<domain>#<anchor>`
        with `sourceRef` equal to that identifier and section-level `sourceRefs`
        copied from `sources_manifest.json`). The "Source references" heading is
        bibliographic metadata and is not indexed as a learner section.
        """
        manifest_path = kb_root / "sources_manifest.json"
        manifest = json.loads(manifest_path.read_text(encoding="utf-8"))
        indexed_sections = 0
        section_re = re.compile(r"^##\s+(.+?)\s*$", re.MULTILINE)
        for domain in manifest.get("domains", []):
            domain_id = str(domain["domainId"])
            domain_order = int(domain["order"])
            domain_title = str(domain["title"])
            path = kb_root / str(domain["file"])
            text = path.read_text(encoding="utf-8")
            section_defs = {int(section["order"]): section for section in domain.get("sections", [])}
            matches = list(section_re.finditer(text))
            seen_anchors: dict[str, int] = {}
            for idx, match in enumerate(matches):
                heading = match.group(1).strip()
                end = matches[idx + 1].start() if idx + 1 < len(matches) else len(text)
                body = text[match.end():end].strip()
                if heading.lower() == "source references":
                    continue
                definition = section_defs.get(idx + 1, {})
                anchor = str(definition.get("anchor") or re.sub(r"[^a-z0-9]+", "-", heading.lower()).strip("-"))
                if anchor in seen_anchors:
                    seen_anchors[anchor] += 1
                    anchor = f"{anchor}-{seen_anchors[anchor]}"
                else:
                    seen_anchors[anchor] = 1
                source_id = f"kb:{domain_id}#{anchor}"
                title = f"{domain_title}: {heading}"
                refs = list(definition.get("sourceRefs") or [])
                metadata = {
                    "sourceRef": source_id,
                    "sourceRefs": refs,
                    "domainId": domain_id,
                    "domainNumber": domain_order,
                    "domainTitle": domain_title,
                    "sectionTitle": heading,
                    "sectionAnchor": anchor,
                    "sectionOrder": idx + 1,
                    "path": f"knowledge_sources/networking/{domain['file']}",
                    "approvalStatus": "curated_original",
                    "contentLanguage": "en",
                }
                content = f"{heading}\n\n{body}".strip()
                self.upsert_source(
                    source_id=source_id,
                    source_type="curated_reference",
                    title=title,
                    language="en",
                    topic=domain_id,
                    content=content,
                    metadata=metadata,
                    approval_status="curated_original",
                )
                pieces = chunk_text(content, max_chars=900, overlap=120) or [content]
                chunks = []
                for chunk_idx, piece in enumerate(pieces):
                    chunks.append({
                        "chunk_id": f"{source_id}::chunk-{chunk_idx+1:02d}",
                        "source_type": "curated_reference",
                        "title": title,
                        "language": "en",
                        "topic": domain_id,
                        "content": piece,
                        "metadata": {
                            **metadata,
                            "chunkIndex": chunk_idx + 1,
                            "chunkCount": len(pieces),
                        },
                        "content_hash": sha256_text(piece),
                    })
                self.replace_chunks(source_id, chunks)
                indexed_sections += 1
        return indexed_sections

    def _glossary_match(self, query: str) -> tuple[list[str], set[str]]:
        """Returns English expansion terms and the matched glossary domains.

        Glossary entries carry a curated ``domain`` field. A matched term gives
        a small domain prior during section ranking (handled in ``search``);
        the prior is only a tie-breaker-style boost, never a filter, so evidence
        from any domain can still be retrieved and cited.
        """
        if not self._glossary_entries:
            return [], set()
        query_tokens: list[str] = []
        for raw in _TOKEN_RE.findall(query):
            token = _normalize_token(raw)
            for variant in _token_variants(token):
                if variant not in query_tokens:
                    query_tokens.append(variant)
        if not query_tokens:
            return [], set()
        normalized_query = " " + " ".join(query_tokens) + " "
        expansion: list[str] = []
        seen: set[str] = set()
        domains: set[str] = set()
        for entry in self._glossary_entries:
            alias_values = []
            for key in ("aliasesAr", "aliasesEn"):
                alias_values.extend(str(value) for value in entry.get(key) or [])
            for key in ("ar", "en"):
                if entry.get(key):
                    alias_values.append(str(entry[key]))
            matched = False
            for alias in alias_values:
                alias_tokens = _alias_token_sequences(alias)
                if not alias_tokens:
                    continue
                if f" {' '.join(alias_tokens)} " in normalized_query:
                    matched = True
                    break
            if not matched:
                continue
            if entry.get("domain"):
                domains.add(str(entry["domain"]))
            english_terms: list[str] = []
            for key in ("aliasesEn", "en"):
                english_terms.extend(str(value) for value in (entry.get(key) if isinstance(entry.get(key), list) else [entry.get(key)] if entry.get(key) else []))
            for token in _TOKEN_RE.findall(" ".join(english_terms)):
                token = token.lower()
                if len(token) < 2 or _is_stopword(token) or token in seen:
                    continue
                seen.add(token)
                expansion.append(token)
        return expansion, domains

    def _glossary_expansion(self, query: str) -> list[str]:
        return self._glossary_match(query)[0]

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

    def search(self, query: str, *, limit: int = 5, language: str | None = None, include_glossary: bool = False) -> list[RetrievedChunk]:
        glossary_terms, glossary_domains = self._glossary_match(query)
        expanded = _content_tokens(query) + glossary_terms
        fts_query = _normalize_fts_query(" ".join(expanded), max_terms=28)
        if not fts_query:
            return []
        limit = max(1, min(int(limit), 10))
        query_term_set = {variant for token in expanded for variant in _token_variants(token)}
        sql = """
            SELECT
                c.chunk_id, c.source_id, c.source_type, c.title, c.language, c.topic, c.content, c.metadata_json,
                bm25(document_chunks_fts) AS rank
            FROM document_chunks_fts
            JOIN document_chunks c ON c.chunk_id = document_chunks_fts.chunk_id
            WHERE document_chunks_fts MATCH ?
        """
        params: list[Any] = [fts_query]
        if not include_glossary:
            sql += " AND c.source_type <> 'glossary'"
        if language:
            sql += " AND c.language = ?"
            params.append(language)
        sql += " ORDER BY rank ASC LIMIT ?"
        params.append(max(limit * 8, 40))  # fetch extra for section dedupe/reranking
        rows = self.db.query_all(sql, tuple(params))
        candidates: list[RetrievedChunk] = []
        seen_sources: set[str] = set()
        for row in rows:
            meta = json.loads(row["metadata_json"] or "{}")
            dedupe_key = str(meta.get("sourceRef") or row["source_id"])
            if dedupe_key in seen_sources:
                continue
            seen_sources.add(dedupe_key)
            # bm25() returns smaller/negative for better matches; invert for display.
            base_score = float(-row["rank"]) if row["rank"] is not None else 0.0
            title_tokens = {
                variant
                for raw in _TOKEN_RE.findall(str(row["title"] or ""))
                for variant in _token_variants(_normalize_token(raw))
            }
            title_matches = len(query_term_set & title_tokens)
            # Section titles are strong relevance evidence: prefer a section whose
            # heading explicitly names the asked concepts over a passing mention.
            score = base_score + 3.5 * title_matches
            # Curated glossary matches carry domain metadata; use it as a modest
            # prior so a query naming a domain term prefers that domain's section.
            if meta.get("domainId") in glossary_domains:
                score += 8.0
            candidates.append(RetrievedChunk(
                chunk_id=row["chunk_id"],
                source_id=row["source_id"],
                source_type=row["source_type"],
                title=row["title"],
                language=row["language"],
                topic=row["topic"],
                content=row["content"],
                score=round(score, 4),
                metadata=meta,
            ))
        candidates.sort(key=lambda chunk: chunk.score, reverse=True)
        return candidates[:limit]
