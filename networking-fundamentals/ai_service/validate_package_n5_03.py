from pathlib import Path
import hashlib
import json
import sys

ROOT = Path(__file__).resolve().parent
manifest = json.loads((ROOT / "PACKAGE_MANIFEST.json").read_text(encoding="utf-8"))
required = [
    "main.py", "app/main.py", "app/settings.py", "app/schemas.py",
    "app/service.py", "app/providers/base.py", "app/providers/llama_cpp.py",
    "app/providers/unavailable.py", "tests/test_api.py", "requirements.txt",
    ".env.example", "N5-03_INTERNAL_API_CONTRACT.md", "README.md",
]
missing = [name for name in required if not (ROOT / name).is_file()]
if missing:
    print("FAIL: missing files:", missing)
    sys.exit(1)
if manifest.get("generationEnabledByDefault") is not False:
    raise SystemExit("FAIL: generation must be disabled by default")
if manifest.get("modelSelected") is not False:
    raise SystemExit("FAIL: this package must not claim a selected model")
if manifest.get("firebaseIntegrated") is not False:
    raise SystemExit("FAIL: Firebase must remain outside this scaffold")
print(f"PASS: N5-03 package manifest and {len(required)} required files verified.")
