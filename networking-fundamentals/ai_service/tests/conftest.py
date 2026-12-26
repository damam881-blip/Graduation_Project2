"""Test isolation for the local AI service.

Importing ``main`` instantiates the module-level production app, which now
initializes RAG and its SQLite database during normal startup. Keep pytest
from touching the real ``data/ai_tutor.db`` and reference files by forcing the
module-level app to skip RAG and redirecting any explicit RAG tests to a
temporary database before test modules import ``main``.
"""

from __future__ import annotations

import os
import shutil
import tempfile
from pathlib import Path

_TEST_TEMP_DIR = Path(tempfile.mkdtemp(prefix="ai-service-pytest-"))
os.environ["AI_DB_PATH"] = str(_TEST_TEMP_DIR / "data" / "ai_tutor.db")
os.environ["AI_DISABLE_RAG"] = "1"


def pytest_sessionfinish(session, exitstatus) -> None:
    shutil.rmtree(_TEST_TEMP_DIR, ignore_errors=True)
