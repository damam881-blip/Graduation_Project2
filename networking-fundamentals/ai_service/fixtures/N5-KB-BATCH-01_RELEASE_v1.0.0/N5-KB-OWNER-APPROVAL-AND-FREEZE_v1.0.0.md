# N5 Knowledge Base — Owner Approval & Freeze Record

**Release:** `N5-KB-BATCH-01-1.0.0`  
**Knowledge Base version:** `1.0.0`  
**Approval date:** 2026-12-18 (Africa/Cairo)  
**Decision:** APPROVED AND FROZEN

## Approval scope

The project owner explicitly approved the five bilingual Knowledge Units contained in `N5-02C_BATCH_01_FINAL_AUDIT_v1`:

1. `KU-NET-001` — OSI and TCP/IP Models
2. `KU-NET-002` — Ethernet and LAN
3. `KU-NET-003` — ARP and Next-Hop Resolution
4. `KU-IP-001` — IPv4 and RFC 1918
5. `KU-SUBNET-001` — CIDR and Subnetting

The approval covers the English master content and reviewed Arabic adaptations in the consolidated bilingual snapshot. It updates `contentStatus` and `approvalStatus` to `approved` and recalculates each record checksum. Per-unit `unitVersion` remains integer `2`; Knowledge Base release version `1.0.0` is a separate version namespace.

## Freeze controls

- This release is immutable. Do not edit its records or registry in place.
- Any subsequent correction or expansion must create a new Knowledge Base release and updated checksums.
- The source registry snapshot is frozen as Registry v7 (34 unique source IDs).
- Retrieval policy remains one shared networking corpus. Current lesson context is additive (`boost_only`); `hardFilterByCurrentLesson` remains `false`.
- No BM25 index has been built or populated by this release operation.
- No production export has been performed. The existing N3 `aiSections` exporter was not modified or invoked. A dedicated Knowledge Unit ingestion adapter is required before retrieval indexing.
- No quiz/checkpoint content, answer keys, correct answers, grading data, or quiz-bank payloads are included.

## Validation

The release validator checks: exactly five English and five Arabic records; expected unit inventory and bilingual section parity; approved statuses; integer `unitVersion=2`; canonical SHA-256 record checksums; source-reference resolution against Registry v7 at unit and section levels; shared retrieval policy; and absence of assessment leakage.

**Freeze status:** complete after the package validator passes and the exact archive is preserved in the project Google Drive.
