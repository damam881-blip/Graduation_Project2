from __future__ import annotations

import json
from typing import Any

from .db import Database, new_id, utc_now


class ChatStore:
    def __init__(self, db: Database) -> None:
        self.db = db

    def create_session(self, user_uid: str, title: str | None = None) -> dict[str, Any]:
        now = utc_now()
        session_id = new_id("chat")
        clean_title = (title or "New conversation").strip() or "New conversation"
        with self.db.session() as conn:
            conn.execute(
                """
                INSERT INTO chat_sessions(id, user_uid, title, created_at, updated_at, last_message_at, message_count, is_deleted)
                VALUES (?, ?, ?, ?, ?, NULL, 0, 0)
                """,
                (session_id, user_uid, clean_title, now, now),
            )
        return self.get_session(user_uid, session_id)  # type: ignore[return-value]

    def list_sessions(self, user_uid: str, limit: int = 50) -> list[dict[str, Any]]:
        limit = max(1, min(int(limit), 100))
        return self.db.query_all(
            """
            SELECT id, user_uid, title, created_at, updated_at, last_message_at, message_count
            FROM chat_sessions
            WHERE user_uid = ? AND is_deleted = 0
            ORDER BY COALESCE(last_message_at, updated_at) DESC, updated_at DESC
            LIMIT ?
            """,
            (user_uid, limit),
        )

    def get_session(self, user_uid: str, session_id: str) -> dict[str, Any] | None:
        return self.db.query_one(
            """
            SELECT id, user_uid, title, created_at, updated_at, last_message_at, message_count
            FROM chat_sessions
            WHERE id = ? AND user_uid = ? AND is_deleted = 0
            """,
            (session_id, user_uid),
        )

    def delete_session(self, user_uid: str, session_id: str) -> bool:
        with self.db.session() as conn:
            # Hard delete so FK cascades remove messages/sources.
            cur = conn.execute(
                """
                DELETE FROM chat_sessions
                WHERE id = ? AND user_uid = ? AND is_deleted = 0
                """,
                (session_id, user_uid),
            )
            return cur.rowcount > 0

    def touch_session_title(self, user_uid: str, session_id: str, title: str) -> None:
        title = title.strip()[:80] or "New conversation"
        with self.db.session() as conn:
            conn.execute(
                """
                UPDATE chat_sessions SET title = ?, updated_at = ?
                WHERE id = ? AND user_uid = ? AND is_deleted = 0
                """,
                (title, utc_now(), session_id, user_uid),
            )

    def add_message(
        self,
        *,
        user_uid: str,
        session_id: str,
        role: str,
        content: str,
        model: str | None = None,
        grounded: bool | None = None,
        language: str | None = None,
        meta: dict[str, Any] | None = None,
        sources: list[dict[str, Any]] | None = None,
    ) -> dict[str, Any]:
        if role not in {"user", "assistant", "system"}:
            raise ValueError("invalid role")
        content = (content or "").strip()
        if not content:
            raise ValueError("content is required")
        now = utc_now()
        message_id = new_id("msg")
        grounded_val = None if grounded is None else (1 if grounded else 0)
        with self.db.session() as conn:
            owns = conn.execute(
                "SELECT id, message_count, title FROM chat_sessions WHERE id = ? AND user_uid = ? AND is_deleted = 0",
                (session_id, user_uid),
            ).fetchone()
            if not owns:
                raise KeyError("session not found")
            conn.execute(
                """
                INSERT INTO chat_messages(id, session_id, user_uid, role, content, created_at, model, grounded, language, meta_json)
                VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
                """,
                (
                    message_id,
                    session_id,
                    user_uid,
                    role,
                    content,
                    now,
                    model,
                    grounded_val,
                    language,
                    json.dumps(meta or {}, ensure_ascii=False),
                ),
            )
            for source in sources or []:
                conn.execute(
                    """
                    INSERT INTO message_sources(
                        id, message_id, session_id, user_uid, source_id, source_type, title,
                        course_id, lesson_id, section_id, language, snippet, score, metadata_json
                    ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
                    """,
                    (
                        new_id("src"),
                        message_id,
                        session_id,
                        user_uid,
                        str(source.get("sourceId") or source.get("source_id") or ""),
                        str(source.get("sourceType") or source.get("source_type") or "unknown"),
                        str(source.get("title") or source.get("lessonTitle") or source.get("source_id") or "Source"),
                        source.get("courseId") or source.get("course_id"),
                        source.get("lessonId") or source.get("lesson_id"),
                        source.get("sectionId") or source.get("section_id"),
                        source.get("language"),
                        source.get("snippet"),
                        source.get("score"),
                        json.dumps(source.get("metadata") or {}, ensure_ascii=False),
                    ),
                )
            # Auto-title from first user message.
            if role == "user" and int(owns["message_count"]) == 0 and (owns["title"] == "New conversation" or not owns["title"]):
                title = content[:80].strip()
                conn.execute("UPDATE chat_sessions SET title = ? WHERE id = ?", (title or "New conversation", session_id))
            conn.execute(
                """
                UPDATE chat_sessions
                SET updated_at = ?, last_message_at = ?, message_count = message_count + 1
                WHERE id = ? AND user_uid = ?
                """,
                (now, now, session_id, user_uid),
            )
        return self.get_message(user_uid, session_id, message_id)  # type: ignore[return-value]

    def get_message(self, user_uid: str, session_id: str, message_id: str) -> dict[str, Any] | None:
        msg = self.db.query_one(
            """
            SELECT id, session_id, user_uid, role, content, created_at, model, grounded, language, meta_json
            FROM chat_messages
            WHERE id = ? AND session_id = ? AND user_uid = ?
            """,
            (message_id, session_id, user_uid),
        )
        if not msg:
            return None
        msg["meta"] = json.loads(msg.pop("meta_json") or "{}")
        msg["grounded"] = None if msg["grounded"] is None else bool(msg["grounded"])
        msg["sources"] = self.list_message_sources(user_uid, message_id)
        return msg

    def list_messages(self, user_uid: str, session_id: str, limit: int = 200) -> list[dict[str, Any]]:
        limit = max(1, min(int(limit), 500))
        rows = self.db.query_all(
            """
            SELECT id, session_id, user_uid, role, content, created_at, model, grounded, language, meta_json
            FROM chat_messages
            WHERE session_id = ? AND user_uid = ?
            ORDER BY created_at ASC, id ASC
            LIMIT ?
            """,
            (session_id, user_uid, limit),
        )
        result = []
        for row in rows:
            row["meta"] = json.loads(row.pop("meta_json") or "{}")
            row["grounded"] = None if row["grounded"] is None else bool(row["grounded"])
            row["sources"] = self.list_message_sources(user_uid, row["id"])
            result.append(row)
        return result

    def list_message_sources(self, user_uid: str, message_id: str) -> list[dict[str, Any]]:
        rows = self.db.query_all(
            """
            SELECT source_id, source_type, title, course_id, lesson_id, section_id, language, snippet, score, metadata_json
            FROM message_sources
            WHERE message_id = ? AND user_uid = ?
            ORDER BY rowid ASC
            """,
            (message_id, user_uid),
        )
        for row in rows:
            row["metadata"] = json.loads(row.pop("metadata_json") or "{}")
        return rows
