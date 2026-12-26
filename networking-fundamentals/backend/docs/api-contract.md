# Backend API Contract — v1

**Owner:** Developer A (backend)
**Audience:** Developer B (Flutter), both developers during defense preparation
**Machine-readable companion:** [`openapi.yaml`](./openapi.yaml)
**Status:** N0-N3 behavior and tests are documented as implemented; the N4 operations below are implemented and documented here.

---

## 1. Versioning decision (recorded, N1-11)

- The MVP contract is **version 1**.
- The success/error envelope intentionally has **no `schemaVersion` field** and **no correlation ID**.
- Adding either is a **contract change**, not an implementation detail: it must be agreed by both developers and covered by regression tests before adoption.
- Within the MVP, changes are **additive or internal**. Any change that removes/renames a field, changes a status code, or changes an error `code` string requires a documented decision here first.

## 2. Transport and base URLs

| Environment | Base URL |
|---|---|
| Local emulator (host machine) | `http://127.0.0.1:5001/demo-networking-p1/us-central1` |
| From the Android device over LAN (N7) | `http://<laptop-LAN-IP>:5001/demo-networking-p1/us-central1` |

- Project ID: `demo-networking-p1` (emulator-only demo project).
- `GET /health`, `GET /me`, `GET /studentAccess` and `GET /adminAccess` are **GET-only**; `POST /profile` and `POST /deleteAccount` are **POST-only** (§5.5, §5.6).
- Every response sets `Cache-Control: no-store`.
- A `405` response also sets `Allow: GET` (GET-only endpoints) or `Allow: POST` (POST-only endpoints).
- `127.0.0.1` is correct for the laptop only. The phone must use the laptop's LAN IP (N7-01).

## 3. Response envelopes

Every response is exactly one of these two shapes. No other top-level keys exist.

**Success**
```json
{
  "success": true,
  "data": {}
}
```

**Failure**
```json
{
  "success": false,
  "error": {
    "code": "FORBIDDEN",
    "message": "You do not have permission to access this resource."
  }
}
```

`success` is the discriminator. Clients must not read `data` when `success` is `false`, and must not read `error` when it is `true`.

## 4. Error catalog

| `error.code` | HTTP | Canonical message | When it occurs |
|---|---|---|---|
| `UNAUTHENTICATED` | 401 | A valid Bearer token is required. | No `Authorization` header, or not exactly `Bearer <token>` |
| `INVALID_TOKEN` | 401 | The authentication token is invalid. | Token supplied but rejected (invalid, expired, revoked, disabled account) |
| `FORBIDDEN` | 403 | You do not have permission to access this resource. | Authenticated but not a current holder of the required role; live role ≠ token role; disabled account; account deleted; a deletion tombstone exists for the UID (V-20 guard) |
| `METHOD_NOT_ALLOWED` | 405 | Only GET requests are supported. | Any verb other than GET on a GET-only endpoint (HTTP method is checked before authentication) |
| `METHOD_NOT_SUPPORTED` | 405 | This HTTP method is not supported for this endpoint. | Any verb other than POST on `POST /profile`. Kept separate because `METHOD_NOT_ALLOWED`'s message is GET-specific and is already asserted byte-for-byte |
| `AUTH_SERVICE_UNAVAILABLE` | 503 | Authorization service is temporarily unavailable. | Unexpected failure while reading the current user record |
| `PROFILE_UNAVAILABLE` | 503 | The profile service is temporarily unavailable. | Firestore rejected or failed the profile read/create |
| `DELETION_UNAVAILABLE` | 503 | The account deletion service is temporarily unavailable. | Unexpected failure while writing the tombstone, deleting the Auth user, or purging user data during `POST /deleteAccount` |

`message` is human-readable and may be displayed, but **clients must branch on `code`**, never on `message` text.

| `INVALID_REQUEST` | 400 | The request is invalid. | Malformed or invalid N4 request. |
| `NOT_FOUND` | 404 | The requested resource was not found. | Unknown quiz, attempt, lesson, or checkpoint. |
| `STATE_CONFLICT` | 409 | The requested operation conflicts with current state. | Attempt state or other state precondition conflict. |
| `COOLDOWN_ACTIVE` | 409 | This quiz is temporarily unavailable. | Per-quiz cooldown; `error.details.cooldownUntil` is the server timestamp. |
| `IDEMPOTENCY_KEY_CONFLICT` | 409 | The idempotency key was used for a different request. | Same key with a different canonical request. |
| `ANSWER_REVISION_CONFLICT` | 409 | The answer changed; reload the acknowledged answer. | Stale `expectedRevision`; `error.details.currentAnswer` and `currentRevision` identify current acknowledgement. |
| `SERVICE_UNAVAILABLE` | 503 | The service is temporarily unavailable. | Temporary N4 service failure; retry with backoff. |

## 5. Endpoints

### 5.1 `GET /health` — public

No authentication.

`200`
```json
{
  "success": true,
  "data": {
    "status": "ok",
    "service": "networking-backend"
  }
}
```

`405` → error envelope with `METHOD_NOT_ALLOWED`.

### 5.2 `GET /me` — verified identity

Requires `Authorization: Bearer <Firebase ID token>`.

`200`
```json
{
  "success": true,
  "data": {
    "uid": "verified-uid-example"
  }
}
```

- `uid` always comes from the verified token. Sending `?uid=` or a UID header has **no effect** (tested).
- `401` → `UNAUTHENTICATED` or `INVALID_TOKEN`
- `405` → `METHOD_NOT_ALLOWED`

### 5.3 `GET /studentAccess` — Student role only

Requires a verified token whose **live** Firebase Auth role is `student`.

`200`
```json
{
  "success": true,
  "data": {
    "uid": "verified-uid-example",
    "role": "student"
  }
}
```

- `401` → `UNAUTHENTICATED` / `INVALID_TOKEN`
- `403` → `FORBIDDEN`
- `405` → `METHOD_NOT_ALLOWED`
- `503` → `AUTH_SERVICE_UNAVAILABLE`

### 5.4 `GET /adminAccess` — Admin role only

Same rules as `/studentAccess`; the successful payload contains `"role": "admin"`.

**Role rules (tested behavior):**
- Student → Student endpoint: allowed.
- Student → Admin endpoint: `403`.
- Admin → Admin endpoint: allowed.
- Admin → Student endpoint: `403` (roles are strict, not hierarchical).
- No role / unknown role (e.g. `teacher`): `403`.
- Role removed after the token was issued: old token → `403`.
- Student promoted after the token was issued: old token → `403` until the token is refreshed.
- Disabled account: `401` `INVALID_TOKEN`.
- Role/UID supplied via query string or custom headers: ignored.

### 5.5 `POST /profile` — provision the caller's profile

Requires `Authorization: Bearer <Firebase ID token>`. The request has **no
body**; any body is ignored (tested).

`200` — created on the first call, `created: false` on every later call
(idempotent, safe to retry):
```json
{
  "success": true,
  "data": {
    "uid": "verified-uid-example",
    "displayName": "Sara Ahmed",
    "preferredLanguage": "en",
    "role": "student",
    "status": "active",
    "created": true
  }
}
```

- `users/{uid}` is created with the **Admin SDK only**. N2-04 sets
  `allow create: if false`, so a direct client write is rejected with `403`
  (tested in `tests/profile.http.test.mjs`).
- `uid`, `email` and `displayName` come from the verified token; `role`,
  `status` and the timestamps are server-owned. Client-supplied `uid`, `role`,
  `status` or `email` never reach the document (tested).
- `displayName` is trimmed and capped at 80 characters per the N2 field
  contract; `preferredLanguage` defaults to `en` and stays owner-writable
  through the normal rules path.
- `401` → `UNAUTHENTICATED` / `INVALID_TOKEN`
- `405` → `METHOD_NOT_SUPPORTED` with `Allow: POST`
- `503` → `PROFILE_UNAVAILABLE` (retryable; never loop)

First-time provisioning assigns the trusted `role: "student"` custom claim on
the Firebase Auth user when that user has no `role` claim yet, before creating
`users/{uid}`. An existing custom `role` claim (for example an operator-created
Admin) is preserved, and later `/profile` calls never re-grant a removed claim.
The current ID token does not yet carry the new claim, so clients must refresh
it after a successful `POST /profile` before calling role-gated endpoints; the
Flutter client does this atomically in `ProfileApi.provision()`.

### 5.6 `POST /deleteAccount` — delete the caller's account

Requires `Authorization: Bearer <Firebase ID token>`. The request has **no
body**; any body is ignored.

**Client precondition:** re-authenticate with the account password
(`EmailAuthProvider` → `reauthenticateWithCredential`) immediately before
calling this endpoint. The MVP server trusts the verified token; token
revocation is the separate F-01 finding.

`200` — the full purge ran during this request:
```json
{
  "success": true,
  "data": {
    "uid": "verified-uid-example",
    "status": "purged"
  }
}
```

One call executes the documented purge order (`data-model.md` §7):

1. `accountTombstones/{uid}` with `status: "deleted"` and the profile's
   `status: "deleted"` are written in **one transaction**, before anything
   is purged. The tombstone records `requestedAt`, `deletedAt`,
   `purgeAfter` (30-day grace), `reason: "userRequest"`, `lastKnownRole`
   and a generated `requestId`.
2. The Firebase Auth user is deleted; `auth/user-not-found` is tolerated.
   `authDeletedAt` is stamped on the tombstone.
3. The five private subcollections are purged recursively:
   `courseProgress`, `lessonProgress`, `attempts`, `quizState`,
   `idempotency`.
4. The profile document is deleted.
5. The tombstone advances to `status: "purged"` (with `purgedAt`) and is
   **never deleted**.

Behavior notes:

- **Resumable:** a retry after a partial failure finds the tombstone in
  `deleted` state and continues the sequence instead of failing.
- **Fail closed:** a tombstone already in `purged` state returns `403`
  (`FORBIDDEN`) and no further writes happen.
- **V-20 guard:** `POST /profile` refuses to run for any UID that has a
  tombstone (`403` `FORBIDDEN`), so a stale token cannot recreate a
  deleted or purged profile.
- `401` → `UNAUTHENTICATED` / `INVALID_TOKEN` (the Auth emulator also
  rejects tokens of deleted users, so a repeat call usually fails here)
- `403` → `FORBIDDEN`
- `405` → `METHOD_NOT_SUPPORTED` with `Allow: POST`
- `503` → `DELETION_UNAVAILABLE` (retryable; the retry resumes)

## 6. Flutter client contract (Developer B)

1. **Token handling**
   - Obtain the ID token from Firebase Auth and send `Authorization: Bearer <idToken>`.
   - Never send `uid`, `role`, or any authorization flag in query strings or custom headers.
   - On `401`, refresh the token once and retry; if it still fails, sign the user out and route to login.

2. **Parsing**
   - Parse into a sealed result: `ApiSuccess<T>` / `ApiFailure`.
   - Switch on `success`; only then read `data` or `error`.
   - Switch on `error.code` for behavior; use `message` for display.

3. **Status handling**

| Status | Client behavior |
|---|---|
| 200 | Use `data` |
| 401 | Refresh token once → retry → otherwise sign out |
| 403 | Show permission message; do not retry |
| 405 | Treat as a client bug; log it, do not retry |
| 503 | Show "service unavailable"; retry with backoff, never loop |
| Network error | Treat as offline; official operations are online-only |

4. **No caching** — protected responses are `no-store`; do not persist them.

5. **Suggested Dart shape** (illustrative; naming is Developer B's choice)
```dart
sealed class ApiResult<T> {
  const ApiResult();
}

final class ApiSuccess<T> extends ApiResult<T> {
  final T data;
  const ApiSuccess(this.data);
}

final class ApiFailure extends ApiResult<Never> {
  final String code;
  final String message;
  final int status;
  const ApiFailure(this.code, this.message, this.status);
}
```

6. **Guest mode** — guests never call `/me`, `/studentAccess`, or
   `/adminAccess`; protected actions must show the registration call-to-action.

7. **Profile provisioning** — after a successful sign-in or registration, call
   `POST /profile` once with the fresh ID token. It is idempotent, so retrying
   after a `503` or a network error is safe. A profile failure must **not** be
   reported as a failed registration: the Auth account already exists. Surface
   it as a retryable warning and let the user continue.

8. **Account deletion** — re-authenticate with the password first, call
   `POST /deleteAccount` once, and only then clear the local session and
   route to welcome. Branch on `error.code`: `DELETION_UNAVAILABLE` (503)
   is retryable because the backend resumes; `401`/`403` means the account
   is already gone — sign out locally and route to welcome.

## 7. Verification evidence

The contract above is enforced by automated tests (run after `npm run build`):

```powershell
cd E:\Graduation_Project2\networking-fundamentals\backend
node --test .\tests\api-contract.http.test.mjs .\tests\auth.http.test.mjs .\tests\health.http.test.mjs .\tests\firestore.rules.test.mjs .\functions\tests\api-contract.test.cjs .\functions\tests\authorization.http.test.cjs
```

Last recorded result: **43/43 passing** (Authorization 16, Auth 6, Health 5, Firestore-deny-all 4, API unit 7, API HTTP 5), plus `npm run build` and `npm run lint` clean. This is the N1 subset; the current full gate is **177/177** (N2 suites included) plus **11/11** catalog tests.

Profile provisioning (N3 addendum) is covered by
`tests/profile.http.test.mjs` — 8/8 passing on 2026-11-17:

```powershell
cd E:\Graduation_Project2_GitHub\networking-fundamentals\backend
node --test .\tests\profile.http.test.mjs
```

Account deletion (N3 addendum 2) is covered by
`tests/delete-account.http.test.mjs` (9 tests: method, auth, full purge
order, fail-closed repeat, stale-token rejection, tombstone write denial,
live-token tombstone guard) and `functions/tests/delete-account.test.cjs`
(3 tests: full purge, resume, fail-closed `FORBIDDEN`):

```powershell
cd E:\Graduation_Project2_GitHub\networking-fundamentals\backend
node --test .\tests\delete-account.http.test.mjs
cd .\functions
node --test .\tests\delete-account.test.cjs
```

The unit tests fail if the envelope gains an undocumented field, if a status/message mapping changes, or if a code is added without updating the documented catalog.

## 8. Content reads and explicit non-goals in v1

**Content reads (D-09, recorded at N3-01).** Approved course content is read by the Flutter client through the **Firebase client SDK**, subject to `firestore.rules`. N3 adds **no** Functions read endpoints for courses, lessons, or quizzes.

| Data | Guest | Signed-in student |
|---|---|---|
| `system/publishedContentVersion`, active version metadata | read | read |
| Course metadata (all 6) | read | read |
| Lessons/quizzes in `course-01` | read | read |
| Lessons/quizzes in later courses | deny | read only when own `courseProgress.status != "locked"` |
| `quizBanks/**`, `aiSections/**`, `private/**` | deny | deny |
| `attempts`, `quizState`, `idempotency`, tombstones, `adminAudit` | deny | deny |

Quiz **lists** must include `where("courseId", "==", <courseId>)`; an unconstrained list fails closed by design. Lesson lists are path-scoped, so no `courseId` filter is needed there. The exact read sequence, ordering, and error handling are in [`content-read-n3.md`](./content-read-n3.md). Functions endpoints remain health/auth/role checks in N3. The N0-N3 content-read behavior remains implemented. The approved N4 domain operations are documented in [§9](#9-approved-n4-assessmentprogress-operations).

Non-goals:

- No `schemaVersion`, no correlation IDs, no request IDs in public bodies.
- No API pagination, filtering, or bulk endpoints.
- No batch/offline endpoints; official operations are online-only.


## 9. Approved N4 assessment/progress operations

N4 adds exactly six implemented operations: `POST /submitCheckpointAnswer`, `POST /startQuiz`, `GET /getQuizStatus`, `POST /saveQuizAnswer`, `POST /finishQuiz`, and `GET /getStudentProgress`. No separate lesson-completion operation exists; lesson completion is part of `finishQuiz`. N0-N3 endpoints, authentication, authorization, and the existing response envelope remain unchanged.

All six operations require a verified Firebase Bearer token and derive the UID only from that token. Every user-data mutation checks `accountTombstones/{uid}` and fails closed. Every response uses `{ "success": true, "data": ... }` or `{ "success": false, "error": { "code", "message", "details?" } }`; `details` is optional conflict metadata and does not change the established N0-N3 envelope. All responses use `Cache-Control: no-store`.

### 9.1 N4 status and error behavior

All six operations return HTTP 200 for success, including an incorrect checkpoint answer as a normal business result. The N4 error catalog is:

| Code | HTTP | Meaning and details |
|---|---:|---|
| `INVALID_REQUEST` | 400 | Malformed or invalid request. |
| `UNAUTHENTICATED` / `INVALID_TOKEN` | 401 | Existing authentication failures. |
| `FORBIDDEN` | 403 | Authenticated but not eligible/authorized, including tombstone denial. |
| `NOT_FOUND` | 404 | Unknown quiz, attempt, lesson, or checkpoint. |
| `STATE_CONFLICT` | 409 | Attempt or other state precondition conflict. |
| `COOLDOWN_ACTIVE` | 409 | Per-quiz cooldown; `error.details.cooldownUntil` is the server timestamp. |
| `IDEMPOTENCY_KEY_CONFLICT` | 409 | Same key used with a different canonical request. |
| `ANSWER_REVISION_CONFLICT` | 409 | Stale revision; `error.details.currentAnswer` is the acknowledged answer or null and `error.details.currentRevision` is its revision, or zero when absent. The answer is not changed. |
| `METHOD_NOT_ALLOWED` | 405 | Unsupported method on a GET operation; `Allow: GET`. |
| `METHOD_NOT_SUPPORTED` | 405 | Unsupported method on a POST operation; `Allow: POST`. |
| `SERVICE_UNAVAILABLE` | 503 | Temporary N4 service failure; retry with backoff. |

A same-key, same-canonical-request retry replays the original mutation result while its 24-hour replay record exists. A different request with that key returns `IDEMPOTENCY_KEY_CONFLICT`.

### 9.2 Checkpoint

`POST /submitCheckpointAnswer` request: `{ checkpointId, lessonId, selectedOptionId, idempotencyKey }`. Response data is `{ correct, checkpointPassed, contentVersion, explanation }`, where `explanation` is nullable and is non-null only when `correct` is true. Retries are unlimited and do not consume formal quiz attempts. The backend validates the private checkpoint key and pins the content version used for the result.

### 9.3 Quiz delivery and resume

`POST /startQuiz` request: `{ quizId, idempotencyKey }`. It creates one active attempt or, when one already exists, returns/resumes that same active attempt even if the new request has a different idempotency key. It never creates or charges another attempt in that case. Response data is `{ attemptId, quizId, questionCount, startedAt, deadlineAt, status, question }`, with only the first fixed-draw question returned. A question contains `{ questionIndex, questionId, type, prompt: { en, ar }, options }`; options contain only `{ optionId, text: { en, ar } }`.

`GET /getQuizStatus?quizId=...&questionIndex=...` accepts an optional zero-based `questionIndex` (default `0`) and returns only that question from the active attempt's fixed draw, plus its acknowledged answer. `acknowledgedAnswer` is present and nullable: null means no answer has been acknowledged for that question; otherwise it is `{ selectedOptionId, answerRevision, savedAt }`. It validates ownership, attempt status, deadline, and index. Read operations do not create mutation idempotency records.

The same attempt, pinned content version, fixed draw, question order, option order, acknowledged answers, and server deadline are restored after resume. The cursor is not grading state. Disconnecting, closing, backgrounding, or losing network connectivity never pauses or extends the deadline.

### 9.4 Answers and deadline

`POST /saveQuizAnswer` request: `{ attemptId, questionId, selectedOptionId, expectedRevision, idempotencyKey }`. With no stored answer, `expectedRevision` is `0`; otherwise it must equal the stored revision. The server stores one selected option as `{ selectedOptionId, answerRevision, savedAt }`, where `answerRevision = expectedRevision + 1`, and returns that acknowledgement. A save is rejected with a state error when `now >= deadlineAt`; it cannot extend the deadline. Students may revisit and edit acknowledged answers while the attempt remains active and before the deadline.

`POST /finishQuiz` request: `{ attemptId, idempotencyKey }`. Finish remains allowed after the deadline. Grading uses only server-acknowledged answers; unanswered questions are incorrect. It atomically finalizes the attempt, writes the terminal grade/review, updates quiz state, updates lesson progress, and applies any course unlock. Review is returned only after successful grading of a terminal attempt. Lesson completion remains `checkpointPassed && lessonQuizPassed`.

A finish retry with the same key and canonical request replays the stored response while the idempotency record exists. After the 24-hour replay record expires, the terminal attempt and its stored grade/review remain authoritative: a later finish never re-grades, reopens, or changes that attempt.

### 9.5 Progress and quiz rules

`GET /getStudentProgress` has no owner parameter and returns only the authenticated student's concrete course, lesson, and quiz progress projection. It is read-only and creates no idempotency record. Progress includes checkpoint state, `checkpointContentVersion` (nullable until passed), lesson quiz state, lesson completion, course unlock state, and quiz cycle/cooldown state as applicable.

Each quiz has a private bank with localized prompt/options/explanation, singular `correctOptionId`, difficulty, and pinned content version. Correct answers and explanations are never returned before final grading. `cycleNumber` is one-based in quiz state and attempts. Lesson quizzes are 10 questions/15 minutes/pass 7; final quizzes are 20 questions/30 minutes/pass 14; both pass at 70%. Three unsuccessful formal attempts in a cycle trigger a 30-minute per-quiz cooldown. At `now >= cooldownUntil`, the next cycle may begin and `cycleNumber` increments. Checkpoint retries never affect this counter.

## 10. Approved N5 AI tutor proxy (`invokeAi`)

N5 adds exactly one backend operation: `POST /invokeAi`. It is a trusted proxy in front of the local-only FastAPI AI service; Flutter never calls the AI service directly, and the service's `X-Internal-Token` is never sent to or stored by the client. The response envelope and `Cache-Control: no-store` match the existing contract.

Request body: `{ question, language?, mode?, courseId?, lessonId?, contentVersion?, history? }`.

- `question`: required string, trimmed, 1-1000 characters.
- `language`: `"en"` (default) or `"ar"`; the reply is returned in this language.
- `mode`: `"general"` (default) or `"course"`. Course mode requires `courseId`; `lessonId` requires `courseId`. IDs match `^course-\d{2}$` and `^lesson-\d{2}-\d{2}$`.
- `contentVersion`: optional `^v\d{3}$`. If supplied it must equal the current `system/publishedContentVersion`; otherwise the call is rejected before the AI service is invoked.
- `history`: optional array of at most 10 `{ role: "user" | "assistant", content }` messages (1-2000 characters each), kept only in Flutter memory for the signed-in session. The backend never persists it.

Response data: `{ answer, language, mode, contentVersion, grounded, citations, model }`. `citations` is an array of `{ sourceId, courseId, lessonId, sectionId, lessonTitle, courseTitle }` copied from approved learned-content sections. `grounded: false` means the approved content did not cover the question and `citations` is empty. `model` identifies the adapter (currently `grounded-retrieval-v1`, a deterministic extractive retrieval fallback, not an open-weight generative LLM).

Preconditions enforced in order by the backend proxy:

1. Verified student Bearer token (`UNAUTHENTICATED` / `INVALID_TOKEN`), same as N4.
2. Request shape validation (`INVALID_REQUEST`, 400).
3. Per-student in-memory rate limit of 20 calls per 60 seconds by default (`SERVICE_UNAVAILABLE`, 503, `details.reason: "RATE_LIMITED"`).
4. Active published content version must exist (`SERVICE_UNAVAILABLE`, 503).
5. Stale `contentVersion` returns `STATE_CONFLICT`, 409, `details: { reason: "CONTENT_VERSION_MISMATCH", currentContentVersion }`.
6. Active quiz check: any `users/{uid}/quizState/*` with a non-empty `activeAttemptId` and an unexpired (or unreadable) `activeDeadlineAt` blocks chat with `STATE_CONFLICT`, 409, `details.reason: "ACTIVE_QUIZ"`.
7. In course mode, the course must be unlocked for the student (`course-01` is the default unlocked course; other courses require a non-locked `users/{uid}/courseProgress/{courseId}` record) and the course/lesson must exist in the active content version; otherwise `FORBIDDEN`, 403, `details.reason: "COURSE_NOT_ALLOWED"`.
8. The proxy calls `POST {AI_SERVICE_URL}/v1/chat` with `X-Internal-Token` and an 8-second timeout (`AI_SERVICE_URL` default `http://127.0.0.1:8090`; `AI_INTERNAL_TOKEN` default `local-dev-internal-token`). Non-200 responses, malformed bodies, version drift, connection failures, and timeouts all degrade to `SERVICE_UNAVAILABLE`, 503. Internal error details and the token are never returned to the client.

AI-specific `error.details` values are additive to `ErrorDetails`: `{ reason: "RATE_LIMITED" | "ACTIVE_QUIZ" | "CONTENT_VERSION_MISMATCH" | "COURSE_NOT_ALLOWED", currentContentVersion? }`.

Client behavior (N5-06): chat history is session-only memory, cleared on sign-out/account deletion, and the chat is hidden, in-flight replies discarded, and new sends blocked while a quiz screen is active. On 503 the client shows a controlled unavailable/retry state; it never fabricates a grounded answer or citation.
