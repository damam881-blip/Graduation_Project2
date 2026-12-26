"""Builds the curated knowledge-base manifest and SHA-256 checksum file.

The knowledge base under `knowledge_sources/networking/` is the source of
truth for 22 networking domains. This script parses each Markdown file into
sections, attaches section-level source references from an explicit rule
table, combines them with observed URL verification data and the bilingual
glossary checksum, and writes:

  - sources_manifest.json  (domains, sections, source refs, checksums, verification)
  - checksums.sha256       (reproducible file digests)

Run from `networking-fundamentals/ai_service`:
    python scripts/verify_knowledge_sources.py
    python scripts/build_knowledge_manifest.py
"""
from __future__ import annotations

import hashlib
import json
import re
from datetime import datetime, timezone
from pathlib import Path
from typing import Any

SERVICE_ROOT = Path(__file__).resolve().parents[1]
KB_ROOT = SERVICE_ROOT / "knowledge_sources" / "networking"
REGISTRY_PATH = KB_ROOT / "sources_registry.json"
VERIFICATION_PATH = KB_ROOT / "source_verification.json"
GLOSSARY_PATH = KB_ROOT / "glossary.json"
MANIFEST_PATH = KB_ROOT / "sources_manifest.json"
CHECKSUM_PATH = KB_ROOT / "checksums.sha256"

DOMAIN_TITLE_RE = re.compile(r"^#\s+Domain\s+(\d{2})\s+[—–-]\s+(.+?)\s*$", re.MULTILINE)
SECTION_RE = re.compile(r"^##\s+(.+?)\s*$", re.MULTILINE)

# First matching rule wins. Each rule is (case-insensitive heading substring, source IDs).
# A final "*" rule is the domain default.
SECTION_REF_RULES: dict[int, list[tuple[str, list[str]]]] = {
    1: [
        ("*", ["netacad-home", "microsoft-learn-home"]),
    ],
    2: [
        ("failure scenarios", ["netacad-home"]),
        ("*", ["netacad-home"]),
    ],
    3: [
        ("osi seven-layer", ["netacad-home", "rfc1122"]),
        ("tcp/ip model", ["rfc1122", "netacad-home"]),
        ("encapsulation", ["rfc1122", "netacad-home"]),
        ("*", ["rfc1122", "netacad-home"]),
    ],
    4: [
        ("wireless access point", ["ieee-802-11", "wifi-alliance-home"]),
        ("modem", ["netacad-home"]),
        ("firewall", ["nist-csf", "netacad-home"]),
        ("router", ["netacad-home", "rfc1122"]),
        ("switch", ["ieee-802-3", "netacad-home"]),
        ("hub", ["ieee-802-3", "netacad-home"]),
        ("*", ["ieee-802-3", "netacad-home"]),
    ],
    5: [
        ("wireless transmission", ["ieee-802-11", "netacad-home"]),
        ("copper", ["ieee-802-3", "netacad-home"]),
        ("coaxial", ["ieee-802-3", "netacad-home"]),
        ("fiber", ["ieee-802-3", "netacad-home"]),
        ("performance metrics", ["netacad-home"]),
        ("*", ["ieee-802-3", "netacad-home"]),
    ],
    6: [
        ("ethernet ii frame", ["ieee-802-3"]),
        ("mac addresses", ["ieee-802-3"]),
        ("switch mac", ["ieee-802-3", "netacad-home"]),
        ("collision and broadcast", ["ieee-802-3", "netacad-home"]),
        ("*", ["ieee-802-3", "netacad-home"]),
    ],
    7: [
        ("arp (", ["rfc826"]),
        ("ipv6 neighbor", ["rfc4861"]),
        ("common arp problems", ["rfc826", "rfc4861"]),
        ("link-layer", ["rfc826", "rfc4861"]),
        ("*", ["rfc826", "rfc4861"]),
    ],
    8: [
        ("public and private", ["rfc1918", "rfc3022"]),
        ("special-use", ["rfc1918", "rfc3927", "rfc791"]),
        ("apipa", ["rfc3927"]),
        ("subnet mask", ["rfc791", "rfc1122"]),
        ("ipv4 address structure", ["rfc791"]),
        ("*", ["rfc791", "rfc1918"]),
    ],
    9: [
        ("binary, decimal", ["rfc4632", "netacad-home"]),
        ("formulas", ["rfc4632", "netacad-home"]),
        ("worked examples", ["rfc4632", "netacad-home"]),
        ("finding the subnet", ["rfc4632", "netacad-home"]),
        ("vlsm", ["rfc4632", "netacad-home"]),
        ("*", ["rfc4632", "netacad-home"]),
    ],
    10: [
        ("compression and expansion", ["rfc5952", "rfc8200"]),
        ("prefixes and common", ["rfc8200", "rfc4291"]),
        ("slaac", ["rfc4861", "rfc4862"]),
        ("ipv6 vs ipv4", ["rfc8200", "rfc4861"]),
        ("address structure", ["rfc8200"]),
        ("*", ["rfc8200", "rfc4861", "rfc4862", "rfc5952"]),
    ],
    11: [
        ("rip, ospf, bgp", ["rfc2328", "rfc2453", "rfc4271"]),
        ("packet forwarding", ["rfc1122", "netacad-home"]),
        ("static vs dynamic", ["netacad-home", "rfc2328"]),
        ("metrics and next hop", ["rfc2328", "rfc4271", "netacad-home"]),
        ("routing troubleshooting", ["netacad-home", "microsoft-learn-home", "kernel-man-pages"]),
        ("*", ["netacad-home", "rfc2328", "rfc4271"]),
    ],
    12: [
        ("access and trunk ports", ["ieee-802-1q"]),
        ("vlans", ["ieee-802-1q", "netacad-home"]),
        ("inter-vlan", ["ieee-802-1q", "netacad-home"]),
        ("spanning tree", ["ieee-802-1d", "netacad-home"]),
        ("switch operation", ["ieee-802-3", "ieee-802-1q"]),
        ("*", ["ieee-802-1q", "ieee-802-1d", "netacad-home"]),
    ],
    13: [
        ("tcp (transmission", ["rfc9293", "rfc5681"]),
        ("udp (user", ["rfc768", "rfc9868"]),
        ("tcp vs udp", ["rfc9293", "rfc768"]),
        ("transport layer role", ["rfc9293", "rfc768"]),
        ("*", ["rfc9293", "rfc768", "rfc5681"]),
    ],
    14: [
        ("http and https", ["rfc9110", "rfc9112", "rfc9113", "rfc9114"]),
        ("dns", ["rfc1034", "rfc1035", "rfc7766", "rfc9210"]),
        ("dhcp", ["rfc2131"]),
        ("email protocols", ["rfc5321", "rfc1939", "rfc3501"]),
        ("ntp and snmp", ["rfc5905"]),
        ("ftp and sftp", ["netacad-home"]),
        ("ssh", ["netacad-home"]),
        ("*", ["netacad-home"]),
    ],
    15: [
        ("dns resolution", ["rfc1034", "rfc1035", "rfc7766", "rfc9210"]),
        ("dhcp address", ["rfc2131"]),
        ("nat and pat", ["rfc3022", "rfc1918"]),
        ("services working together", ["rfc1034", "rfc2131", "rfc9110"]),
        ("*", ["netacad-home", "rfc1034", "rfc2131"]),
    ],
    16: [
        ("wi-fi fundamentals", ["ieee-802-11", "wifi-alliance-home"]),
        ("ssid", ["ieee-802-11"]),
        ("frequency bands", ["ieee-802-11"]),
        ("wi-fi generations", ["ieee-802-11", "wifi-alliance-home"]),
        ("security: wpa2", ["wifi-alliance-home", "ieee-802-11"]),
        ("wireless troubleshooting", ["netacad-home", "microsoft-learn-home", "ieee-802-11"]),
        ("*", ["ieee-802-11", "wifi-alliance-home"]),
    ],
    17: [
        ("encryption and tls", ["rfc9846"]),
        ("firewalls", ["nist-csf", "cisa-home"]),
        ("ids and ips", ["nist-csf", "cisa-home"]),
        ("segmentation", ["nist-csf", "cisa-home"]),
        ("common network threats", ["nist-csf", "cisa-home"]),
        ("secure networking", ["nist-csf", "cisa-home"]),
        ("authentication, authorization", ["nist-csf", "netacad-home"]),
        ("*", ["nist-csf", "cisa-home"]),
    ],
    18: [
        ("command reference", ["microsoft-learn-home", "kernel-man-pages"]),
        ("systematic methodology", ["netacad-home"]),
        ("ad-hoc diagnostics", ["netacad-home", "microsoft-learn-home", "kernel-man-pages"]),
        ("*", ["netacad-home", "microsoft-learn-home", "kernel-man-pages"]),
    ],
    19: [
        ("cloud service and deployment", ["nist-sp-800-145"]),
        ("virtualization and hypervisors", ["microsoft-azure-vnet"]),
        ("virtual networks, subnets", ["microsoft-azure-vnet", "rfc3022"]),
        ("cloud security controls", ["microsoft-azure-vnet", "nist-csf"]),
        ("load balancing", ["microsoft-azure-vnet"]),
        ("hybrid connectivity and dns", ["microsoft-azure-vnet", "rfc1034", "rfc3022"]),
        ("*", ["microsoft-azure-vnet", "nist-sp-800-145"]),
    ],
    20: [
        ("network apis and data models", ["rfc6241", "rfc7950", "rfc8040"]),
        ("control plane, data plane", ["rfc6241", "rfc7950"]),
        ("configuration management and infrastructure", ["rfc6241", "rfc7950", "rfc8040"]),
        ("safe automation", ["rfc6241", "rfc7950"]),
        ("*", ["rfc6241", "rfc7950", "rfc8040"]),
    ],
    21: [
        ("monitoring protocols", ["rfc7011", "rfc5905"]),
        ("performance metrics", ["netacad-home"]),
        ("interface counters", ["netacad-home", "ieee-802-3"]),
        ("qos (quality", ["netacad-home"]),
        ("troubleshooting methodology", ["netacad-home", "microsoft-learn-home", "kernel-man-pages"]),
        ("*", ["netacad-home", "rfc7011"]),
    ],
    22: [
        ("iot protocols", ["oasis-mqtt-v5", "rfc7252", "rfc4944", "thread-benefits"]),
        ("internet of things (iot) basics", ["nistir-8259", "cisa-home"]),
        ("edge and fog", ["nistir-8259", "cisa-home"]),
        ("it/ot convergence", ["cisa-home", "nistir-8259"]),
        ("sd-wan", ["netacad-home", "nistir-8259"]),
        ("5g and wireless", ["ieee-802-11", "netacad-home"]),
        ("securing iot", ["nistir-8259", "cisa-home"]),
        ("*", ["nistir-8259", "cisa-home", "netacad-home"]),
    ],
}

# Additional standards cited in prose without a URL in the registry.
EXTRA_REFERENCE_LABELS = {
    "rfc4291": "RFC 4291 — IP Version 6 Addressing Architecture (superseded by RFC 8200/4291 updates)",
}


def sha256_file(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def slugify(text: str) -> str:
    slug = re.sub(r"[^a-z0-9]+", "-", text.lower()).strip("-")
    return re.sub(r"-{2,}", "-", slug) [:80] or "section"


def parse_document(path: Path) -> dict[str, Any]:
    text = path.read_text(encoding="utf-8")
    title_match = DOMAIN_TITLE_RE.search(text)
    if not title_match:
        raise ValueError(f"{path.name}: missing '# Domain NN — Title' heading")
    order = int(title_match.group(1))
    title = title_match.group(2).strip()
    # Split before each '## ' heading.
    matches = list(SECTION_RE.finditer(text))
    sections: list[dict[str, Any]] = []
    for index, match in enumerate(matches):
        heading = match.group(1).strip()
        start = match.end()
        end = matches[index + 1].start() if index + 1 < len(matches) else len(text)
        body = text[start:end].strip()
        sections.append({
            "order": index + 1,
            "title": heading,
            "anchor": slugify(heading),
            "body": body,
        })
    return {
        "domainId": path.stem,
        "order": order,
        "title": title,
        "file": path.name,
        "sha256": sha256_file(path),
        "sections": sections,
    }


def refs_for(domain_order: int, heading: str) -> list[str]:
    rules = SECTION_REF_RULES.get(domain_order)
    if not rules:
        raise ValueError(f"No section reference rules for domain {domain_order}")
    lowered = heading.lower()
    for pattern, refs in rules:
        if pattern == "*" or pattern.lower() in lowered:
            return list(refs)
    raise ValueError(f"No default rule for domain {domain_order}")


def main() -> int:
    registry = json.loads(REGISTRY_PATH.read_text(encoding="utf-8"))
    sources_by_id = {source["sourceId"]: source for source in registry["sources"]}
    verification_by_id: dict[str, dict[str, Any]] = {}
    verification_meta: dict[str, Any] = {"checkedAt": None, "note": "verify_knowledge_sources.py has not been run"}
    if VERIFICATION_PATH.exists():
        verification = json.loads(VERIFICATION_PATH.read_text(encoding="utf-8"))
        verification_meta = {"checkedAt": verification.get("checkedAt"), "summary": verification.get("summary")}
        verification_by_id = {item["sourceId"]: item for item in verification.get("results", [])}

    documents = [parse_document(path) for path in sorted(KB_ROOT.glob("[0-9][0-9]_*.md"))]
    if len(documents) != 22:
        raise SystemExit(f"Expected 22 domain documents, found {len(documents)}")
    seen_orders = [doc["order"] for doc in documents]
    if seen_orders != list(range(1, 23)):
        raise SystemExit(f"Domain order must be 1..22, found {seen_orders}")

    used_sources: set[str] = set()
    manifest_domains: list[dict[str, Any]] = []
    for doc in documents:
        manifest_sections = []
        for section in doc["sections"]:
            refs = refs_for(doc["order"], section["title"])
            if section["title"].lower() == "source references":
                refs = []
            for ref in refs:
                if ref not in sources_by_id and ref not in EXTRA_REFERENCE_LABELS:
                    raise SystemExit(f"{doc['file']} references unknown source {ref}")
                if ref in sources_by_id:
                    used_sources.add(ref)
            manifest_sections.append({
                "order": section["order"],
                "title": section["title"],
                "anchor": section["anchor"],
                "sourceRefs": refs,
            })
        manifest_domains.append({
            "domainId": doc["domainId"],
            "order": doc["order"],
            "title": doc["title"],
            "file": doc["file"],
            "sha256": doc["sha256"],
            "sectionCount": len(manifest_sections),
            "sections": manifest_sections,
        })

    sources = []
    for source in registry["sources"]:
        observed = verification_by_id.get(source["sourceId"], {})
        entry = dict(source)
        entry["verification"] = {
            "checkedAt": observed.get("checkedAt"),
            "httpStatus": observed.get("httpStatus"),
            "finalUrl": observed.get("finalUrl"),
            "pageTitle": observed.get("pageTitle"),
            "reachable": observed.get("reachable", False),
            "error": observed.get("error"),
        }
        sources.append(entry)

    glossary_meta = None
    if GLOSSARY_PATH.exists():
        glossary = json.loads(GLOSSARY_PATH.read_text(encoding="utf-8"))
        glossary_meta = {
            "file": GLOSSARY_PATH.name,
            "sha256": sha256_file(GLOSSARY_PATH),
            "entryCount": len(glossary.get("entries", [])),
        }

    manifest = {
        "schemaVersion": 1,
        "knowledgeBaseId": "networking-tutor-22-domains",
        "generatedAt": datetime.now(timezone.utc).isoformat().replace("+00:00", "Z"),
        "contentLanguage": "en",
        "bilingualGlossary": glossary_meta,
        "sourceVerification": verification_meta,
        "licenseNote": "All explanations are original educational text authored for this project; external standards and documentation are referenced for further reading, not copied.",
        "domainCount": len(manifest_domains),
        "sectionCount": sum(domain["sectionCount"] for domain in manifest_domains),
        "domains": manifest_domains,
        "sources": sources,
    }
    MANIFEST_PATH.write_text(json.dumps(manifest, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")

    # checksums.sha256 covers every Markdown domain file, the glossary, the
    # sources registry, and the generated manifest itself.
    checksum_targets = sorted(KB_ROOT.glob("[0-9][0-9]_*.md")) + [REGISTRY_PATH, MANIFEST_PATH]
    if GLOSSARY_PATH.exists():
        checksum_targets.append(GLOSSARY_PATH)
    lines = []
    for target in checksum_targets:
        lines.append(f"{sha256_file(target)}  {target.name}")
    CHECKSUM_PATH.write_text("\n".join(lines) + "\n", encoding="utf-8")
    unreferenced = sorted(set(sources_by_id) - used_sources)
    reachable = sum(1 for source in sources if source["verification"]["reachable"])
    print(f"Domains: {manifest['domainCount']}, sections: {manifest['sectionCount']}, sources: {len(sources)} ({reachable} reachable), glossary entries: {glossary_meta['entryCount'] if glossary_meta else 0}")
    if unreferenced:
        print(f"Warning: registry sources not referenced by any section: {unreferenced}")
    print(f"Wrote {MANIFEST_PATH}")
    print(f"Wrote {CHECKSUM_PATH}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
