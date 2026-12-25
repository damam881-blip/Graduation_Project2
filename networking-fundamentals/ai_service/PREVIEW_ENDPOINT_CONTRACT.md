# N5-04 Internal Preview Endpoint Contract — v0.1.0

## Route

`POST /internal/v1/preview-answer`

This is an authenticated **private development endpoint only**. It is not a Flutter/student endpoint and must not be exposed through a public ingress.

## Authentication

- Header: `X-AI-Internal-Token`
- Uses the same constant-time internal-token check as `/internal/v1/generate-draft`.
- An unset token fails closed with HTTP 503.
- A missing or incorrect caller token is rejected.

## Request

```json
{
  "language": "en",
  "question": "What does ARP do?",
  "contentVersion": "content-v1",
  "knowledgeBaseReleaseId": "N5-KB-BATCH-01-1.0.0",
  "courseId": "networking-101",
  "lessonId": "subnetting-lesson"
}
```

`courseId` and `lessonId` are optional learning-context metadata. If `lessonId` is supplied, `courseId` is required. Neither field limits retrieval scope. UI-only fields such as `uiMode`, `displayLabel`, `General Tutor`, and `Course Tutor` are not part of the backend contract and are rejected as extra fields.

The endpoint accepts no student identity, Firebase token, quiz state, quiz question, assessment key, or grading data. It must be called only by a trusted private backend/test harness, never directly from the Flutter client.

## Response safety fields

Every successful preview response is forcibly marked:

- `studentFacingEligible: false`
- `semanticEntailment: "not_performed"`
- `integrationStatus: "development_preview_only"`
- `previewOnly: true`

These flags are defense-in-depth. They do not replace the later N5-05 trusted backend authorization and quiz-state checks.

## Required opt-in switches

All switches default to `false` unless otherwise noted:

- `AI_PREVIEW_ENDPOINT_ENABLED=false`
- `AI_GENERATION_ENABLED=false`
- `AI_ALLOW_UNAPPROVED_GATE_PREVIEW=false`

The provisional Evidence Gate v2.1 has not passed independent held-out v4. To run an explicitly authorized internal preview only, an operator must separately set all three switches to true, configure a private `AI_INTERNAL_TOKEN`, select a local provider, and keep the endpoint on a private development network. Do not enable the provisional gate in production or for students.

The model provider remains loopback-only (`llama.cpp` at `127.0.0.1`/localhost/`::1`). No external AI service is supported.

## Pinned knowledge base

- Release: `N5-KB-BATCH-01-1.0.0`
- Directory default: `fixtures/N5-KB-BATCH-01_RELEASE_v1.0.0`
- The loader verifies the release checksums before use.
- A request release mismatch returns HTTP 409.
- A missing/corrupt fixture fails closed with HTTP 503.

## Resource controls

The endpoint shares the adapter's `asyncio.Semaphore`, request timeout, and maximum question length. Busy capacity returns HTTP 503 and `Retry-After: 2`; model timeout returns HTTP 504; provider unavailability returns HTTP 503.

## Deliberate limitations

- BM25 v2.0.0 is used; experimental BM25 v2.1.2 aliases are not included.
- Evidence Gate v2.1 is development-only and pending independent held-out v4.
- Finalizer checks are structural, provenance, technical-marker, and lexical heuristics. They do not prove semantic entailment.
- A fake provider is used by automated tests. This package does not select, download, or prove performance of a real model on the target MSI laptop.
- Student-facing responses remain disabled. N5-05 must later enforce trusted backend identity, eligibility, and active-quiz restrictions.
