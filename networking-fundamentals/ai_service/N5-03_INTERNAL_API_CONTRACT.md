# N5-03 Internal Inference Contract (Development Draft)

Status: development-only adapter contract. Not a public/mobile API and not approved for Firebase integration.

## Endpoint

`POST /internal/v1/generate-draft`

Required header: `X-AI-Internal-Token` (shared secret held by trusted local backend and AI service; never Flutter).

The service must bind to loopback (`127.0.0.1`) during local development. It must not be exposed publicly. The only configured model backend in this package is a loopback llama.cpp server exposing an OpenAI-compatible `/v1/chat/completions` endpoint.

## Request

- `mode`: `general` or `course`.
- `language`: `en` or `ar`.
- `question`: non-empty student question.
- `contentVersion`: current approved application content version, supplied by trusted backend.
- `knowledgeBaseReleaseId`: must equal the pinned release configured for this service.
- `courseId`: required in course mode.
- `lessonId`: optional in course mode; forbidden in general mode.
- `evidence`: 1–5 retrieved evidence chunks. Each chunk must be approved, belong to the same pinned release and requested language, and carry at least one source reference whose `reviewStatus` starts with `Verified`.

No Firebase token, student ID, quiz state, quiz question, answer key, grading explanation or chat history is accepted by this service.

## Response

`draftAnswer`, language, `contentVersion`, KB release, model identifier, finish reason, token usage, `groundingStatus=not_validated`, and `finalizationRequired=true`.

This is an internal draft only. It MUST NOT be returned directly to a student. N5-04 must implement localized prompts, claim/evidence validation, and source citation assembly before any student-facing response is possible.

## Failure behavior

- 401: missing/invalid internal caller token.
- 409: knowledge-base release mismatch.
- 413: request/evidence budget exceeded.
- 422: schema, language, approval, source, or scope validation failed.
- 503: generation disabled, local provider unavailable, or concurrency budget exhausted.
- 504: local model timed out.

The `/health/live` N5-00 contract remains exactly `{ "status": "ok", "service": "networking-ai" }`. `/health/ready` is a separate readiness signal and does not replace liveness.

## Current execution gates

Generation is disabled by default. The model provider defaults to `disabled`. No model is selected by this package. No external AI endpoint is supported. The adapter can be enabled only after a local model is selected and configured, and remains behind the internal token.
