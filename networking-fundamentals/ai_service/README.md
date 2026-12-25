# N5-04 Internal Preview Endpoint — Development v0.1.0

This patch adds an authenticated internal preview route to the already validated N5-03 + N5-04 Unified Tutor development workspace.

## Important safety defaults

- `AI_PREVIEW_ENDPOINT_ENABLED=false`
- `AI_GENERATION_ENABLED=false`
- `AI_ALLOW_UNAPPROVED_GATE_PREVIEW=false`
- `studentFacingEligible` is always forced to `false`.
- `semanticEntailment` remains `not_performed`.
- This is not a student-facing endpoint. Do not call it from Flutter or expose it publicly.
- Evidence Gate v2.1 is still provisional pending independent held-out v4.
- Automated tests use a fake provider; no final model has been selected or tested on the MSI laptop.

## What this patch adds

- `POST /internal/v1/preview-answer`
- Constant-time `X-AI-Internal-Token` authentication, reused from N5-03.
- Lazy loading of the pinned, frozen KB fixture with checksum verification.
- One shared Networking retrieval pipeline for both frontend entry labels.
- Optional `courseId`/`lessonId` additive context; not a retrieval hard filter.
- The existing N5-04 prompt, provisional Evidence Gate, finalizer, and N5-03 local provider.
- The same concurrency semaphore and request timeout used by the adapter.
- Explicit opt-in guard for the unapproved development gate.

## Apply in Google Colab

The existing workspace expected by the previous N5-04 integration step is:

```python
ROOT = Path(
    "/content/N5_03_ADAPTER_CHECK/"
    "N5-03_LOCAL_MODEL_ADAPTER_DEV"
)
```

Upload this ZIP, run its validator, then apply the patch with:

```python
import shutil
from pathlib import Path

PATCH = Path("/content/N5_04_PREVIEW_PATCH/N5-04_INTERNAL_PREVIEW_ENDPOINT_DEV_v0.1.0")

for name in ["main.py", "settings.py", "schemas.py"]:
    shutil.copy2(PATCH / "app" / name, ROOT / "app" / name)

shutil.rmtree(ROOT / "app" / "n5_04", ignore_errors=True)
shutil.copytree(PATCH / "app" / "n5_04", ROOT / "app" / "n5_04")

shutil.copytree(PATCH / "fixtures", ROOT / "fixtures", dirs_exist_ok=True)

for test_file in (PATCH / "tests").glob("*.py"):
    shutil.copy2(test_file, ROOT / "tests" / test_file.name)
```

Then run all tests in a separate Python process:

```python
import subprocess, sys

result = subprocess.run(
    [sys.executable, "-m", "unittest", "discover", "-s", "tests", "-t", ".", "-v"],
    cwd=ROOT,
    text=True,
    capture_output=True,
)
print(result.stdout)
print(result.stderr)
print("EXIT CODE:", result.returncode)
```

Expected: **68 tests, 0 failures, 0 errors, exit code 0**.

## Local package validation

Run:

```bash
python validate_preview_patch.py
```

This checks required files and SHA-256 hashes. It does not replace the test suite or the later real-model/device acceptance tests.

See `PREVIEW_ENDPOINT_CONTRACT.md` for the request, authentication, feature flags, response guarantees, and limitations.
