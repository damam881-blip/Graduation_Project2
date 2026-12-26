from __future__ import annotations

import json
import os
from dataclasses import dataclass
from pathlib import Path
from typing import Any

from .db import Database
from .knowledge import KnowledgeIndex, RetrievedChunk
from .llm import DeterministicFallbackAdapter, LLMAdapter, select_adapter
from .store import ChatStore
from snapshot import load_snapshot_document
from tutor import KnowledgeBase, load_sections


@dataclass
class RagConfig:
    db_path: Path
    snapshot_path: Path
    required_content_version: str = "v004"
    knowledge_dir: Path | None = None
    curated_dir: Path | None = None


class RagService:
    def __init__(self, config: RagConfig, adapter: LLMAdapter | None = None) -> None:
        self.config = config
        self.db = Database(config.db_path)
        self.store = ChatStore(self.db)
        self.index = KnowledgeIndex(self.db)
        self.adapter = adapter or select_adapter()
        self.fallback = DeterministicFallbackAdapter()
        self.snapshot = None
        self.indexed_sources = 0

    def initialize(self) -> None:
        self.db.migrate()
        self.snapshot = load_snapshot_document(self.config.snapshot_path, self.config.required_content_version)
        snapshot_doc = json.loads(Path(self.config.snapshot_path).read_text(encoding="utf-8"))
        self.indexed_sources = self.index.index_snapshot_sections(snapshot_doc)
        # Load deterministic KB for fallback/grounded answering.
        _, sections = load_sections(self.config.snapshot_path, self.config.required_content_version)
        self.knowledge_base = KnowledgeBase(self.snapshot.content_version, sections, snapshot_checksum=self.snapshot.snapshot_checksum)
        # Index optional local knowledge files.
        knowledge_dir = self.config.knowledge_dir
        if knowledge_dir and knowledge_dir.exists():
            for path in sorted(knowledge_dir.glob("**/*")):
                if not path.is_file():
                    continue
                suffix = path.suffix.lower()
                if suffix in {".txt", ".md"}:
                    self.index.index_text_file(path, source_type="local_reference")
                elif suffix == ".json" and path.name != "networking_reference_v004.json":
                    # Generic JSON knowledge file: list of {title,language,content,...}
                    try:
                        data = json.loads(path.read_text(encoding="utf-8"))
                    except Exception:
                        continue
                    items = data.get("items") if isinstance(data, dict) else data
                    if isinstance(items, list):
                        self._index_json_items(path, items)
        # Index the versioned 22-domain curated knowledge pack, if configured.
        curated_dir = self.config.curated_dir
        if curated_dir and curated_dir.exists():
            glossary_path = curated_dir / "glossary.json"
            if glossary_path.exists():
                self.index.index_glossary(glossary_path)
                self.indexed_sources += 1
            if (curated_dir / "sources_manifest.json").exists():
                self.indexed_sources += self.index.index_curated_knowledge_dir(curated_dir)

    def _index_json_items(self, path: Path, items: list[Any]) -> None:
        for i, item in enumerate(items):
            if not isinstance(item, dict):
                continue
            content = str(item.get("content") or item.get("body") or "").strip()
            if not content:
                continue
            source_id = str(item.get("sourceId") or f"json:{path.stem}:{i+1}")
            title = str(item.get("title") or source_id)
            language = str(item.get("language") or "en")
            topic = item.get("topic")
            metadata = {"sourceRef": source_id, "path": path.name, **(item.get("metadata") or {})}
            self.index.upsert_source(source_id=source_id, source_type=str(item.get("sourceType") or "local_reference"), title=title, language=language, topic=topic, content=content, metadata=metadata)
            pieces = [content]
            chunks = []
            for idx, piece in enumerate(pieces):
                chunks.append({
                    "chunk_id": f"{source_id}::chunk-{idx+1:02d}",
                    "source_type": str(item.get("sourceType") or "local_reference"),
                    "title": title,
                    "language": language,
                    "topic": topic,
                    "content": piece,
                    "metadata": {**metadata, "chunkIndex": idx + 1, "chunkCount": len(pieces)},
                    "content_hash": __import__("hashlib").sha256(piece.encode("utf-8")).hexdigest(),
                })
            self.index.replace_chunks(source_id, chunks)

    def health(self) -> dict[str, Any]:
        return {
            "status": "ok",
            "service": "networking-ai",
            "model": self.adapter.name,
            "fallbackModel": self.fallback.name,
            "requiredContentVersion": self.config.required_content_version,
            "contentVersion": self.snapshot.content_version if self.snapshot else None,
            "loadedContentVersion": self.snapshot.content_version if self.snapshot else None,
            "sectionCount": self.snapshot.section_count if self.snapshot else 0,
            "snapshotChecksum": self.snapshot.snapshot_checksum if self.snapshot else None,
            "snapshotValidation": self.snapshot.validation_status if self.snapshot else "missing",
            "ready": self.snapshot is not None,
            "indexedSources": self.indexed_sources,
            "dbPath": str(self.config.db_path),
        }

    def _retrieve(self, question: str, language: str, *, limit: int = 4) -> list[RetrievedChunk]:
        # Search the requested language and the whole bilingual index. Arabic
        # questions expand through the glossary to English curated sections, so
        # a strict language filter would hide the curated knowledge base and
        # only return the Arabic course snapshot.
        results = self.index.search(question, limit=limit, language=language)
        cross_language = self.index.search(question, limit=limit, language=None)
        seen = {r.chunk_id for r in results}
        for r in cross_language:
            if r.chunk_id in seen:
                continue
            results.append(r)
            seen.add(r.chunk_id)
        results.sort(key=lambda chunk: chunk.score, reverse=True)
        return results[:limit]

    def _assemble_context(self, chunks: list[RetrievedChunk]) -> str:
        parts = []
        for i, chunk in enumerate(chunks, start=1):
            label = chunk.title
            ref = chunk.metadata.get("sourceRef") or chunk.source_id
            parts.append(f"[Source {i}] {label} ({ref})\n{chunk.content.strip()}")
        return "\n\n".join(parts)

    def answer_question(self, *, user_uid: str, question: str, language: str, mode: str = "general", course_id: str | None = None, lesson_id: str | None = None, session_id: str | None = None, history: list[dict[str, str]] | None = None) -> dict[str, Any]:
        question = (question or "").strip()
        if not question:
            raise ValueError("question is required")
        if not self.snapshot:
            raise RuntimeError("snapshot not loaded")

        session = None
        if session_id:
            session = self.store.get_session(user_uid, session_id)
            if not session:
                raise KeyError("session not found")
        else:
            session = self.store.create_session(user_uid)

        self.store.add_message(user_uid=user_uid, session_id=session["id"], role="user", content=question, language=language)

        chunks = self._retrieve(question, language, limit=4)
        # Apply simple scope filter.
        if mode == "course" and (course_id or lesson_id):
            filtered = []
            for c in chunks:
                md = c.metadata
                if course_id and md.get("courseId") != course_id:
                    continue
                if lesson_id and md.get("lessonId") != lesson_id:
                    continue
                filtered.append(c)
            chunks = filtered

        context = self._assemble_context(chunks)
        used_history = history or []
        # Prefer persisted conversation history if available.
        persisted = self.store.list_messages(user_uid, session["id"], limit=12)
        if persisted:
            used_history = [{"role": m["role"], "content": m["content"]} for m in persisted[-8:] if m["role"] in {"user", "assistant"}]

        adapter = self.adapter if self.adapter.is_available() else self.fallback
        # When no real LLM is available, use deterministic grounded retrieval from SQLite-indexed
        # sources (including local reference files) when evidence exists; fall back to the legacy
        # snapshot KnowledgeBase for cases it handles better.
        if isinstance(adapter, DeterministicFallbackAdapter):
            min_score = float(os.environ.get("AI_MIN_EVIDENCE_SCORE", "0.0"))
            strong_chunks = [c for c in chunks if float(c.score) >= min_score]
            if strong_chunks:
                context_for_llm = self._assemble_context(strong_chunks)
                result = self.fallback.generate(question=question, context=context_for_llm, language=language, history=used_history)
                citations = [c.as_citation() for c in strong_chunks]
                result_text = result.text
                grounded = True
                model_name = result.model
                warning = "Deterministic fallback used (no local LLM available)."
                used_fallback = True
            else:
                det = self.knowledge_base.answer(question=question, language=language, mode=mode, course_id=course_id, lesson_id=lesson_id)
                citations = []
                for c in det.citations:
                    citations.append({
                        "sourceId": c.source_id,
                        "sourceType": "general_reference" if (c.course_id == "course-07" or (c.course_id or "") > "course-06") else "course_content",
                        "title": f"{c.course_title} - {c.lesson_title}",
                        "courseId": c.course_id,
                        "lessonId": c.lesson_id,
                        "sectionId": c.section_id,
                        "lessonTitle": c.lesson_title,
                        "courseTitle": c.course_title,
                        "snippet": None,
                        "score": None,
                        "metadata": {"sourceRef": c.source_id, "courseId": c.course_id, "lessonId": c.lesson_id, "sectionId": c.section_id, "lessonTitle": c.lesson_title, "courseTitle": c.course_title},
                    })
                result_text = det.text
                grounded = det.grounded
                model_name = det.model
                warning = None
                used_fallback = True
        else:
            # LLM path: only use retrieval citations, and only claim grounded when evidence is sufficient.
            min_score = float(os.environ.get("AI_MIN_EVIDENCE_SCORE", "0.0"))
            strong_chunks = [c for c in chunks if float(c.score) >= min_score]
            evidence_ok = len(strong_chunks) > 0
            citations = [c.as_citation() for c in strong_chunks] if evidence_ok else []
            context_for_llm = self._assemble_context(strong_chunks) if evidence_ok else ""
            if not evidence_ok:
                result_text = (
                    "I could not find enough relevant local knowledge to answer this question reliably. "
                    "Please ask about a topic covered by the available course or local reference material."
                    if language == "en"
                    else "لم أجد معرفة محلية كافية للإجابة عن هذا السؤال بشكل موثوق. "
                         "يرجى السؤال عن موضوع تغطيه الدروس المتاحة أو المرجع المحلي."
                )
                grounded = False
                model_name = adapter.name
                warning = "Insufficient retrieved evidence; no grounded answer generated."
                used_fallback = False
            else:
                try:
                    result = adapter.generate(question=question, context=context_for_llm, language=language, history=used_history)
                    result_text = result.text
                    model_name = result.model
                    warning = result.warning
                    used_fallback = result.used_fallback
                    grounded = True  # grounded in retrieved context; citations come from retrieval only
                except Exception:
                    result = self.fallback.generate(question=question, context=context_for_llm, language=language, history=used_history)
                    result_text = result.text
                    model_name = self.fallback.name
                    warning = "Primary model unavailable; deterministic fallback used."
                    used_fallback = True
                    grounded = True

        msg = self.store.add_message(
            user_uid=user_uid,
            session_id=session["id"],
            role="assistant",
            content=result_text,
            model=model_name,
            grounded=grounded,
            language=language,
            meta={"mode": mode, "courseId": course_id, "lessonId": lesson_id, "usedFallback": used_fallback, "warning": warning},
            sources=citations,
        )
        return {
            "answer": result_text,
            "citations": citations,
            "model": model_name,
            "contentVersion": self.snapshot.content_version,
            "language": language,
            "mode": mode,
            "grounded": grounded,
            "sessionId": session["id"],
            "messageId": msg["id"] if msg else None,
            "warning": warning,
        }
