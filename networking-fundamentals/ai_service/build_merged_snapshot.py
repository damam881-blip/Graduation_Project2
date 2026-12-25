from __future__ import annotations

import json
from pathlib import Path

from snapshot import (
    MODEL_NAME,
    SNAPSHOT_FORMAT_VERSION,
    canonical_json,
    compute_section_checksum,
    compute_snapshot_checksum,
    load_snapshot_document,
    sha256_text,
)

BASE = Path(__file__).resolve().parent / ".local" / "ai-sections-v004.json"
REF = Path(__file__).resolve().parent / "reference" / "networking_reference_v004.json"
OUT = BASE


def main() -> None:
    base = json.loads(BASE.read_text(encoding="utf-8"))
    ref = json.loads(REF.read_text(encoding="utf-8"))
    # Rebuild idempotently: keep original exported sections, replace local reference sections.
    sections = [s for s in base["sections"] if not str(s.get("courseId", "")).startswith("course-07")]
    existing_ids = {s["aiSectionId"] for s in sections}
    for raw in ref["sections"]:
        if raw["aiSectionId"] in existing_ids:
            continue
        section = dict(raw)
        # Deterministic source checksum for local curated reference content.
        section["sourceChecksum"] = sha256_text(
            canonical_json(
                {
                    "source": ref.get("source", "curated-local-reference"),
                    "aiSectionId": section["aiSectionId"],
                    "body": section["body"],
                }
            )
        )
        section["checksum"] = compute_section_checksum(section)
        sections.append(section)

    document = {
        "snapshotFormatVersion": SNAPSHOT_FORMAT_VERSION,
        "contentVersion": base.get("contentVersion", "v004"),
        "model": MODEL_NAME,
        "sectionCount": len(sections),
        "sections": sections,
    }
    document["snapshotChecksum"] = compute_snapshot_checksum(document)

    # Validate before writing.
    load_snapshot_document_pathlike(document)

    OUT.write_text(
        json.dumps(document, ensure_ascii=False, indent=2) + "\n", encoding="utf-8"
    )
    print(f"wrote {OUT} sections={len(sections)} checksum={document['snapshotChecksum']}")


def load_snapshot_document_pathlike(document: dict) -> None:
    # Reuse the real validator by round-tripping through a temp file.
    import tempfile

    with tempfile.NamedTemporaryFile("w", suffix=".json", delete=False, encoding="utf-8") as f:
        json.dump(document, f, ensure_ascii=False)
        name = f.name
    try:
        load_snapshot_document(Path(name), "v004")
    finally:
        Path(name).unlink(missing_ok=True)


if __name__ == "__main__":
    main()
