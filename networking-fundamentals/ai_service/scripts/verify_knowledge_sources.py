"""Checks URL reachability for every source in sources_registry.json.

Writes knowledge_sources/networking/source_verification.json with the observed
HTTP status, final URL, page title (when HTML), and UTC check timestamp. This
script records facts only: a non-200 response is stored as such, never hidden.
"""
from __future__ import annotations

import json
import re
import sys
import urllib.error
import urllib.request
from datetime import datetime, timezone
from pathlib import Path

SERVICE_ROOT = Path(__file__).resolve().parents[1]
KB_ROOT = SERVICE_ROOT / "knowledge_sources" / "networking"
REGISTRY = KB_ROOT / "sources_registry.json"
OUTPUT = KB_ROOT / "source_verification.json"
TITLE_RE = re.compile(r"<title[^>]*>(.*?)</title>", re.IGNORECASE | re.DOTALL)


def main() -> int:
    registry = json.loads(REGISTRY.read_text(encoding="utf-8"))
    checked_at = datetime.now(timezone.utc).isoformat().replace("+00:00", "Z")
    results = []
    for source in registry["sources"]:
        url = source["url"]
        record = {
            "sourceId": source["sourceId"],
            "url": url,
            "checkedAt": checked_at,
            "httpStatus": None,
            "finalUrl": None,
            "pageTitle": None,
            "reachable": False,
            "error": None,
        }
        try:
            req = urllib.request.Request(url, headers={"User-Agent": "networking-tutor-source-check/1.0"})
            with urllib.request.urlopen(req, timeout=25) as response:
                body = response.read(65536)
                record["httpStatus"] = response.status
                record["finalUrl"] = response.geturl()
                record["reachable"] = 200 <= response.status < 300
                content_type = response.headers.get("Content-Type", "")
                if "html" in content_type.lower() or body.lstrip().lower().startswith(b"<!doctype html"):
                    text = body.decode("utf-8", "replace")
                    match = TITLE_RE.search(text)
                    if match:
                        record["pageTitle"] = re.sub(r"\s+", " ", match.group(1)).strip()[:180]
        except urllib.error.HTTPError as error:
            record["httpStatus"] = error.code
            record["finalUrl"] = error.geturl()
            record["error"] = f"HTTPError {error.code}"
        except Exception as error:  # noqa: BLE001 - report exact failure
            record["error"] = f"{type(error).__name__}: {error}"
        results.append(record)
        marker = "OK " if record["reachable"] else "ERR"
        print(f"{marker} {record['httpStatus']} {source['sourceId']} {url}")
    payload = {
        "schemaVersion": 1,
        "checkedAt": checked_at,
        "summary": {
            "total": len(results),
            "reachable": sum(1 for item in results if item["reachable"]),
            "unreachable": sum(1 for item in results if not item["reachable"]),
        },
        "results": results,
    }
    OUTPUT.write_text(json.dumps(payload, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print(f"Wrote {OUTPUT} ({payload['summary']['reachable']}/{payload['summary']['total']} reachable)")
    return 0 if payload["summary"]["unreachable"] == 0 else 1


if __name__ == "__main__":
    sys.exit(main())
