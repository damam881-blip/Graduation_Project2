from __future__ import annotations

import hashlib
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parent
MANIFEST_PATH = ROOT / "PATCH_MANIFEST.json"
CHECKSUMS_PATH = ROOT / "SHA256SUMS.txt"


def main() -> int:
    if not MANIFEST_PATH.is_file():
        raise SystemExit("PATCH_MANIFEST.json is missing")
    manifest = json.loads(MANIFEST_PATH.read_text(encoding="utf-8"))

    missing = [item for item in manifest["required_files"] if not (ROOT / item).is_file()]
    if missing:
        raise SystemExit("Missing required files: " + ", ".join(missing))
    if not CHECKSUMS_PATH.is_file():
        raise SystemExit("SHA256SUMS.txt is missing")

    checked = 0
    for raw in CHECKSUMS_PATH.read_text(encoding="utf-8").splitlines():
        line = raw.strip()
        if not line:
            continue
        expected, relative = line.split(None, 1)
        relative = relative.lstrip("* ")
        path = ROOT / relative
        if not path.is_file():
            raise SystemExit(f"Checksum target is missing: {relative}")
        actual = hashlib.sha256(path.read_bytes()).hexdigest()
        if actual != expected:
            raise SystemExit(f"SHA256 mismatch: {relative}")
        checked += 1

    kb = ROOT / "fixtures" / "N5-KB-BATCH-01_RELEASE_v1.0.0"
    kb_manifest = json.loads(
        (kb / "N5-KB-RELEASE-MANIFEST_v1.0.0.json").read_text(encoding="utf-8")
    )
    if kb_manifest.get("releaseId") != "N5-KB-BATCH-01-1.0.0":
        raise SystemExit("Unexpected knowledge-base release ID")
    if kb_manifest.get("releaseStatus") != "frozen" or kb_manifest.get("approvalStatus") != "approved":
        raise SystemExit("Knowledge-base fixture is not approved and frozen")

    env_sample = (ROOT / ".env.preview.example").read_text(encoding="utf-8")
    for flag in (
        "AI_GENERATION_ENABLED=false",
        "AI_PREVIEW_ENDPOINT_ENABLED=false",
        "AI_ALLOW_UNAPPROVED_GATE_PREVIEW=false",
    ):
        if flag not in env_sample:
            raise SystemExit(f"Unsafe preview default in environment sample: {flag}")

    print("N5-04 Internal Preview patch validation: PASS")
    print("SHA-256 files verified:", checked)
    print("Pinned KB release:", kb_manifest["releaseId"])
    print("Expected combined tests:", manifest["expected_test_count"])
    print("Student-facing enabled:", manifest["student_facing_enabled"])
    print("Gate status:", manifest["base_versions"]["EvidenceGate"])
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
