/**
 * N4-02 - Assessment HTTP endpoint contract tests.
 *
 * Exercises the six N4 endpoints through the Functions emulator with a
 * throwaway Auth user and a temporary content version. No shared fixtures
 * are reset; the temporary pointer/content is restored in cleanup.
 *
 * Prerequisites: Firestore 127.0.0.1:8080, Auth 127.0.0.1:9099, and
 * Functions 127.0.0.1:5001 (demo-networking-p1).
 */

import test, {after} from "node:test";
import assert from "node:assert/strict";
import {randomUUID} from "node:crypto";
import {createRequire} from "node:module";
import {fileURLToPath} from "node:url";

process.env.FIREBASE_AUTH_EMULATOR_HOST =
  process.env.FIREBASE_AUTH_EMULATOR_HOST || "127.0.0.1:9099";

const requireFromFunctions = createRequire(
  fileURLToPath(new URL("../functions/package.json", import.meta.url))
);
const {getApps, initializeApp} =
  requireFromFunctions("firebase-admin/app");
const {getAuth} = requireFromFunctions("firebase-admin/auth");

if (getApps().length === 0) {
  initializeApp({projectId: "demo-networking-p1"});
}

const adminAuth = getAuth();
const createdAuthUids = [];

const baseUrl =
  "http://127.0.0.1:5001/demo-networking-p1/us-central1";

const authUrl =
  "http://127.0.0.1:9099/identitytoolkit.googleapis.com/v1";

const firestoreBase =
  "http://127.0.0.1:8080/v1/projects/demo-networking-p1/databases/" +
  "(default)/documents";

const PASSWORD = "LocalTestPassword123!";
const VERSION = `v-n4-http-${randomUUID().slice(0, 8)}`;
const LESSON_ID = "lesson-01-01";
const QUIZ_ID = "quiz-c01-l01";
const CHECKPOINT_ID = "checkpoint-01";
const VALID_V4_KEY = "a1b2c3d4-e5f6-4a7b-8c9d-0e1f2a3b4c5d";
const NIL_UUID = "00000000-0000-0000-0000-000000000000";
const NON_V4_UUID = "6ba7b810-9dad-11d1-80b4-00c04fd430c8";
const INVALID_IDEMPOTENCY_KEYS = [NIL_UUID, NON_V4_UUID];

const seededDocPaths = [];
let previousPointerDocument = null;

function firestoreValue(value) {
  if (value === null || value === undefined) {
    return {nullValue: null};
  }
  if (typeof value === "string") {
    return {stringValue: value};
  }
  if (typeof value === "boolean") {
    return {booleanValue: value};
  }
  if (typeof value === "number") {
    assert.equal(Number.isInteger(value), true, "test seeds integers only");
    return {integerValue: String(value)};
  }
  if (Array.isArray(value)) {
    return {arrayValue: {values: value.map(firestoreValue)}};
  }
  if (typeof value === "object") {
    const fields = {};
    for (const [key, nested] of Object.entries(value)) {
      fields[key] = firestoreValue(nested);
    }
    return {mapValue: {fields}};
  }
  throw new Error(`Unsupported seed value: ${typeof value}`);
}

async function ownerRequest(path, init = {}) {
  return fetch(`${firestoreBase}/${path}`, {
    ...init,
    headers: {
      Authorization: "Bearer owner",
      "Content-Type": "application/json",
      ...(init.headers || {}),
    },
  });
}

async function seedDocument(path, data) {
  const fields = {};
  for (const [key, value] of Object.entries(data)) {
    fields[key] = firestoreValue(value);
  }
  const response = await ownerRequest(
    `${path}?currentDocument.exists=false`,
    {
      method: "PATCH",
      body: JSON.stringify({fields}),
    }
  );
  assert.equal(
    response.status,
    200,
    `seed ${path} failed: ${response.status} ${await response.text()}`
  );
  seededDocPaths.push(path);
}

function localized(en, ar) {
  return {en, ar};
}

async function seedContent() {
  const pointerResponse = await ownerRequest(
    "system/publishedContentVersion"
  );
  if (pointerResponse.status === 200) {
    previousPointerDocument = await pointerResponse.json();
  }

  await seedDocument("system/publishedContentVersion", {
    contentVersion: VERSION,
    previousContentVersion: null,
    checksum: "n4-http-test",
    status: "published",
  });

  const lessonBase =
    `contentVersions/${VERSION}/courses/course-01/lessons/${LESSON_ID}`;
  await seedDocument(lessonBase, {
    lessonId: LESSON_ID,
    courseId: "course-01",
    order: 1,
    title: localized("Lesson One", "الدرس الأول"),
    checkpoint: {
      checkpointId: CHECKPOINT_ID,
      afterSectionId: "section-01",
      question: localized("Checkpoint question", "سؤال نقطة التفتيش"),
      options: [
        {optionId: "a", text: localized("Correct", "صحيح")},
        {optionId: "b", text: localized("Wrong", "خطأ")},
      ],
      maxRetries: null,
    },
    status: "approved",
    contentVersion: VERSION,
  });
  await seedDocument(`${lessonBase}/private/checkpointKey`, {
    checkpointId: CHECKPOINT_ID,
    correctOptionId: "a",
    explanation: localized(
      "Checkpoint is correct",
      "نقطة التفتيش صحيحة"
    ),
  });

  await seedDocument(`contentVersions/${VERSION}/quizzes/${QUIZ_ID}`, {
    quizId: QUIZ_ID,
    type: "lesson",
    courseId: "course-01",
    lessonId: LESSON_ID,
    order: 1,
    title: localized("Lesson One Quiz", "اختبار الدرس الأول"),
    timeLimitMinutes: 15,
    questionCount: 10,
    passingScore: 7,
    passingPercent: 70,
    maxAttemptsPerCycle: 3,
    cooldownMinutes: 30,
    bankSize: 12,
    status: "approved",
    contentVersion: VERSION,
  });
  await seedDocument(
    `contentVersions/${VERSION}/quizBanks/${QUIZ_ID}`,
    {
      quizId: QUIZ_ID,
      type: "lesson",
      courseId: "course-01",
      lessonId: LESSON_ID,
      questionCount: 12,
      checksum: "n4-http-bank",
    }
  );
  for (let index = 1; index <= 12; index += 1) {
    const questionId = `q${String(index).padStart(3, "0")}`;
    await seedDocument(
      `contentVersions/${VERSION}/quizBanks/${QUIZ_ID}/questions/` +
      questionId,
      {
        questionId,
        type: "mcq",
        prompt: localized(
          `Question ${questionId}`,
          `سؤال ${questionId}`
        ),
        options: ["a", "b", "c", "d"].map((optionId) => ({
          optionId,
          text: localized(
            `Option ${optionId}`,
            `خيار ${optionId}`
          ),
        })),
        correctOptionId: "a",
        explanation: localized(
          `Explanation ${questionId}`,
          `شرح ${questionId}`
        ),
        difficulty: "easy",
        contentVersion: VERSION,
      }
    );
  }
}

async function cleanupContent() {
  for (const path of seededDocPaths.reverse()) {
    await ownerRequest(path, {method: "DELETE"});
  }
  seededDocPaths.length = 0;

  if (previousPointerDocument !== null) {
    await fetch(`${firestoreBase}/system/publishedContentVersion`, {
      method: "PATCH",
      headers: {
        Authorization: "Bearer owner",
        "Content-Type": "application/json",
      },
      body: JSON.stringify(previousPointerDocument),
    });
  } else {
    await ownerRequest("system/publishedContentVersion", {method: "DELETE"});
  }
}

after(async () => {
  await cleanupContent();
  for (const uid of createdAuthUids) {
    await adminAuth.deleteUser(uid).catch(() => {});
  }
});

async function createSignedInUser(role) {
  const email = `assessment-${randomUUID()}@example.test`;
  const record = await adminAuth.createUser({
    email,
    password: PASSWORD,
    displayName: "Assessment Student",
  });
  createdAuthUids.push(record.uid);
  await adminAuth.setCustomUserClaims(record.uid, {role});

  const signIn = await fetch(
    `${authUrl}/accounts:signInWithPassword?key=demo-api-key`,
    {
      method: "POST",
      headers: {"Content-Type": "application/json"},
      body: JSON.stringify({
        email,
        password: PASSWORD,
        returnSecureToken: true,
      }),
    }
  );
  const created = await signIn.json();
  assert.equal(
    signIn.status,
    200,
    `test user sign-in failed: ${JSON.stringify(created)}`
  );
  return {token: created.idToken, uid: created.localId};
}

async function createProvisionedUser() {
  const user = await createSignedInUser("student");
  const provision = await fetch(`${baseUrl}/profile`, {
    method: "POST",
    headers: {
      Authorization: `Bearer ${user.token}`,
      "Content-Type": "application/json",
    },
  });
  assert.equal(provision.status, 200, "profile provisioning failed");
  return user;
}

async function call(path, {token, method = "POST", body} = {}) {
  const headers = {};
  if (token !== undefined && token !== null) {
    headers.Authorization = `Bearer ${token}`;
  }
  if (body !== undefined) {
    headers["Content-Type"] = "application/json";
  }
  const response = await fetch(`${baseUrl}${path}`, {
    method,
    headers,
    body: body === undefined ? undefined : JSON.stringify(body),
  });
  const text = await response.text();
  return {
    response,
    body: text.length > 0 ? JSON.parse(text) : null,
  };
}

function assertNoStore(response) {
  assert.equal(response.headers.get("cache-control"), "no-store");
}

function assertFailure({response, body}, status, code, withDetails = false) {
  assert.equal(response.status, status);
  assert.equal(body.success, false);
  assert.deepEqual(Object.keys(body), ["success", "error"]);
  assert.equal(body.error.code, code);
  assert.equal(typeof body.error.message, "string");
  const expectedKeys = withDetails ?
    ["code", "message", "details"] :
    ["code", "message"];
  assert.deepEqual(Object.keys(body.error), expectedKeys);
  assertNoStore(response);
}

async function assertRejectsNonV4Keys(endpoint, token, makeBody) {
  for (const idempotencyKey of INVALID_IDEMPOTENCY_KEYS) {
    const result = await call(endpoint, {
      token,
      body: makeBody(idempotencyKey),
    });
    assertFailure(result, 400, "INVALID_REQUEST");
  }
}

test("N4 endpoints enforce methods, authentication, and no-store", async () => {
  const postEndpoints = [
    "/submitCheckpointAnswer",
    "/startQuiz",
    "/saveQuizAnswer",
    "/finishQuiz",
  ];
  for (const endpoint of postEndpoints) {
    const wrongMethod = await fetch(`${baseUrl}${endpoint}`);
    assert.equal(wrongMethod.status, 405);
    assert.equal(wrongMethod.headers.get("allow"), "POST");
    assertNoStore(wrongMethod);
    assert.deepEqual(await wrongMethod.json(), {
      success: false,
      error: {
        code: "METHOD_NOT_SUPPORTED",
        message: "This HTTP method is not supported for this endpoint.",
      },
    });

    const missingToken = await call(endpoint, {body: {}});
    assertFailure(missingToken, 401, "UNAUTHENTICATED");

    const invalidToken = await call(endpoint, {
      token: "not-a-token",
      body: {},
    });
    assertFailure(invalidToken, 401, "INVALID_TOKEN");
  }

  const getEndpoints = ["/getQuizStatus", "/getStudentProgress"];
  for (const endpoint of getEndpoints) {
    const wrongMethod = await call(endpoint, {body: {}});
    assert.equal(wrongMethod.response.status, 405);
    assert.equal(wrongMethod.response.headers.get("allow"), "GET");
    assertNoStore(wrongMethod.response);
    assert.deepEqual(wrongMethod.body, {
      success: false,
      error: {
        code: "METHOD_NOT_ALLOWED",
        message: "Only GET requests are supported.",
      },
    });

    const missingToken = await call(endpoint, {method: "GET"});
    assertFailure(missingToken, 401, "UNAUTHENTICATED");

    const invalidToken = await call(endpoint, {
      method: "GET",
      token: "not-a-token",
    });
    assertFailure(invalidToken, 401, "INVALID_TOKEN");
  }
});

test("N4 HTTP flow returns exact envelopes and conflict details", async () => {
  await seedContent();
  const user = await createProvisionedUser();

  const invalidBody = await call("/startQuiz", {
    token: user.token,
    body: {quizId: QUIZ_ID},
  });
  assertFailure(invalidBody, 400, "INVALID_REQUEST");

  const gated = await call("/startQuiz", {
    token: user.token,
    body: {
      quizId: QUIZ_ID,
      idempotencyKey: randomUUID(),
    },
  });
  assertFailure(gated, 403, "FORBIDDEN");

  const wrongCheckpoint = await call("/submitCheckpointAnswer", {
    token: user.token,
    body: {
      checkpointId: CHECKPOINT_ID,
      lessonId: LESSON_ID,
      selectedOptionId: "b",
      idempotencyKey: randomUUID(),
    },
  });
  assert.equal(wrongCheckpoint.response.status, 200);
  assertNoStore(wrongCheckpoint.response);
  assert.deepEqual(wrongCheckpoint.body, {
    success: true,
    data: {
      correct: false,
      checkpointPassed: false,
      contentVersion: VERSION,
      explanation: null,
    },
  });

  await assertRejectsNonV4Keys(
    "/submitCheckpointAnswer",
    user.token,
    (idempotencyKey) => ({
      checkpointId: CHECKPOINT_ID,
      lessonId: LESSON_ID,
      selectedOptionId: "a",
      idempotencyKey,
    })
  );

  // A valid UUID v4 idempotency key is accepted.
  const checkpointBody = {
    checkpointId: CHECKPOINT_ID,
    lessonId: LESSON_ID,
    selectedOptionId: "a",
    idempotencyKey: VALID_V4_KEY,
  };
  const checkpoint = await call("/submitCheckpointAnswer", {
    token: user.token,
    body: checkpointBody,
  });
  assert.equal(checkpoint.response.status, 200);
  assertNoStore(checkpoint.response);
  assert.deepEqual(checkpoint.body, {
    success: true,
    data: {
      correct: true,
      checkpointPassed: true,
      contentVersion: VERSION,
      explanation: {
        en: "Checkpoint is correct",
        ar: "نقطة التفتيش صحيحة",
      },
    },
  });
  const checkpointReplay = await call("/submitCheckpointAnswer", {
    token: user.token,
    body: checkpointBody,
  });
  assert.deepEqual(checkpointReplay.body, checkpoint.body);

  await assertRejectsNonV4Keys(
    "/startQuiz",
    user.token,
    (idempotencyKey) => ({quizId: QUIZ_ID, idempotencyKey})
  );

  const startKey = randomUUID();
  const start = await call("/startQuiz", {
    token: user.token,
    body: {quizId: QUIZ_ID, idempotencyKey: startKey},
  });
  assert.equal(start.response.status, 200);
  assertNoStore(start.response);
  assert.deepEqual(Object.keys(start.body), ["success", "data"]);
  const started = start.body.data;
  assert.equal(started.quizId, QUIZ_ID);
  assert.equal(started.questionCount, 10);
  assert.equal(started.status, "active");
  assert.equal(started.question.questionIndex, 0);
  assert.equal(started.question.type, "mcq");
  assert.deepEqual(Object.keys(started.question.prompt), ["en", "ar"]);

  const startReplay = await call("/startQuiz", {
    token: user.token,
    body: {quizId: QUIZ_ID, idempotencyKey: startKey},
  });
  assert.deepEqual(startReplay.body, start.body);

  const keyConflict = await call("/startQuiz", {
    token: user.token,
    body: {quizId: "quiz-c01-final", idempotencyKey: startKey},
  });
  assertFailure(keyConflict, 409, "IDEMPOTENCY_KEY_CONFLICT");

  const status = await call(
    `/getQuizStatus?quizId=${QUIZ_ID}&questionIndex=0`,
    {method: "GET", token: user.token}
  );
  assert.equal(status.response.status, 200);
  assertNoStore(status.response);
  assert.deepEqual(Object.keys(status.body), ["success", "data"]);
  assert.equal(status.body.data.attemptId, started.attemptId);
  assert.equal(status.body.data.status, "active");
  assert.equal(
    status.body.data.question.questionId,
    started.question.questionId
  );
  assert.equal(status.body.data.acknowledgedAnswer, null);

  const statusUidQuery = await call(
    `/getQuizStatus?quizId=${QUIZ_ID}&uid=another-user`,
    {method: "GET", token: user.token}
  );
  assert.equal(statusUidQuery.response.status, 200);
  assertNoStore(statusUidQuery.response);
  assert.equal(statusUidQuery.body.data.attemptId, started.attemptId);
  assert.equal(statusUidQuery.body.data.status, "active");

  const statusRoleQuery = await call(
    `/getQuizStatus?quizId=${QUIZ_ID}&role=admin`,
    {method: "GET", token: user.token}
  );
  assert.equal(statusRoleQuery.response.status, 200);
  assertNoStore(statusRoleQuery.response);
  assert.equal(statusRoleQuery.body.data.attemptId, started.attemptId);
  assert.equal(statusRoleQuery.body.data.status, "active");

  const otherUser = await createProvisionedUser();
  const otherCheckpoint = await call("/submitCheckpointAnswer", {
    token: otherUser.token,
    body: {
      checkpointId: CHECKPOINT_ID,
      lessonId: LESSON_ID,
      selectedOptionId: "a",
      idempotencyKey: randomUUID(),
    },
  });
  assert.equal(otherCheckpoint.response.status, 200);
  const otherStart = await call("/startQuiz", {
    token: otherUser.token,
    body: {quizId: QUIZ_ID, idempotencyKey: randomUUID()},
  });
  assert.equal(otherStart.response.status, 200);
  const otherAttemptId = otherStart.body.data.attemptId;
  assert.notEqual(otherAttemptId, started.attemptId);

  const crossUidStatus = await call(
    `/getQuizStatus?quizId=${QUIZ_ID}&uid=${otherUser.uid}`,
    {method: "GET", token: user.token}
  );
  assert.equal(crossUidStatus.response.status, 200);
  assertNoStore(crossUidStatus.response);
  assert.equal(crossUidStatus.body.data.attemptId, started.attemptId);
  assert.equal(
    JSON.stringify(crossUidStatus.body).includes(otherAttemptId),
    false
  );

  const adminUser = await createSignedInUser("admin");
  const adminRoleQuery = await call(
    `/getQuizStatus?quizId=${QUIZ_ID}&role=admin`,
    {method: "GET", token: adminUser.token}
  );
  assertFailure(adminRoleQuery, 403, "FORBIDDEN");

  const questionIds = [];
  for (let index = 0; index < 10; index += 1) {
    if (index === 0) {
      questionIds.push(started.question.questionId);
      continue;
    }
    const item = await call(
      `/getQuizStatus?quizId=${QUIZ_ID}&questionIndex=${index}`,
      {method: "GET", token: user.token}
    );
    assert.equal(item.response.status, 200);
    questionIds.push(item.body.data.question.questionId);
  }

  await assertRejectsNonV4Keys(
    "/saveQuizAnswer",
    user.token,
    (idempotencyKey) => ({
      attemptId: started.attemptId,
      questionId: questionIds[0],
      selectedOptionId: "a",
      expectedRevision: 0,
      idempotencyKey,
    })
  );

  const saveKey = randomUUID();
  const save = await call("/saveQuizAnswer", {
    token: user.token,
    body: {
      attemptId: started.attemptId,
      questionId: questionIds[0],
      selectedOptionId: "a",
      expectedRevision: 0,
      idempotencyKey: saveKey,
    },
  });
  assert.equal(save.response.status, 200);
  assertNoStore(save.response);
  assert.deepEqual(Object.keys(save.body), ["success", "data"]);
  assert.equal(save.body.data.answerRevision, 1);
  assert.equal(save.body.data.selectedOptionId, "a");
  assert.equal(save.body.data.questionId, questionIds[0]);

  const stale = await call("/saveQuizAnswer", {
    token: user.token,
    body: {
      attemptId: started.attemptId,
      questionId: questionIds[0],
      selectedOptionId: "b",
      expectedRevision: 0,
      idempotencyKey: randomUUID(),
    },
  });
  assertFailure(stale, 409, "ANSWER_REVISION_CONFLICT", true);
  assert.deepEqual(Object.keys(stale.body.error.details), [
    "currentAnswer",
    "currentRevision",
  ]);
  assert.equal(stale.body.error.details.currentRevision, 1);
  assert.deepEqual(stale.body.error.details.currentAnswer, {
    selectedOptionId: "a",
    answerRevision: 1,
    savedAt: save.body.data.savedAt,
  });

  // Save six more correct answers and one wrong answer, leaving two blank.
  for (let index = 1; index <= 7; index += 1) {
    const saved = await call("/saveQuizAnswer", {
      token: user.token,
      body: {
        attemptId: started.attemptId,
        questionId: questionIds[index],
        selectedOptionId: index <= 6 ? "a" : "b",
        expectedRevision: 0,
        idempotencyKey: randomUUID(),
      },
    });
    assert.equal(saved.response.status, 200, JSON.stringify(saved.body));
  }

  await assertRejectsNonV4Keys(
    "/finishQuiz",
    user.token,
    (idempotencyKey) => ({
      attemptId: started.attemptId,
      idempotencyKey,
    })
  );

  const finishKey = randomUUID();
  const finish = await call("/finishQuiz", {
    token: user.token,
    body: {attemptId: started.attemptId, idempotencyKey: finishKey},
  });
  assert.equal(finish.response.status, 200);
  assertNoStore(finish.response);
  assert.deepEqual(Object.keys(finish.body), ["success", "data"]);
  const graded = finish.body.data;
  assert.equal(graded.attemptId, started.attemptId);
  assert.equal(graded.quizId, QUIZ_ID);
  assert.equal(graded.status, "finalized");
  assert.equal(graded.correctCount, 7);
  assert.equal(graded.questionCount, 10);
  assert.equal(graded.scorePercent, 70);
  assert.equal(graded.passed, true);
  assert.equal(graded.review.length, 10);
  assert.equal(graded.review[7].selectedOptionId, "b");
  assert.equal(graded.review[7].isCorrect, false);
  assert.equal(graded.review[8].selectedOptionId, null);
  assert.equal(graded.review[8].isCorrect, false);

  const finishReplay = await call("/finishQuiz", {
    token: user.token,
    body: {attemptId: started.attemptId, idempotencyKey: finishKey},
  });
  assert.deepEqual(finishReplay.body, finish.body);

  const terminalStatus = await call(
    `/getQuizStatus?quizId=${QUIZ_ID}`,
    {method: "GET", token: user.token}
  );
  assertFailure(terminalStatus, 409, "STATE_CONFLICT");

  const progress = await call("/getStudentProgress", {
    method: "GET",
    token: user.token,
  });
  assert.equal(progress.response.status, 200);
  assertNoStore(progress.response);
  assert.deepEqual(Object.keys(progress.body), ["success", "data"]);
  assert.deepEqual(Object.keys(progress.body.data), [
    "courses", "lessons", "quizzes",
  ]);
  assert.equal(progress.body.data.courses.length, 1);
  assert.equal(progress.body.data.lessons.length, 1);
  assert.equal(progress.body.data.quizzes.length, 1);
  assert.equal(progress.body.data.lessons[0].isCompleted, true);
  assert.equal(progress.body.data.quizzes[0].passedAt, graded.finalizedAt);

  // Three failures trigger cooldown; details are forwarded over HTTP.
  for (let index = 0; index < 3; index += 1) {
    const attempt = await call("/startQuiz", {
      token: user.token,
      body: {quizId: QUIZ_ID, idempotencyKey: randomUUID()},
    });
    assert.equal(attempt.response.status, 200);
    const failed = await call("/finishQuiz", {
      token: user.token,
      body: {
        attemptId: attempt.body.data.attemptId,
        idempotencyKey: randomUUID(),
      },
    });
    assert.equal(failed.response.status, 200);
    assert.equal(failed.body.data.passed, false);
  }
  const cooldownBlocked = await call("/startQuiz", {
    token: user.token,
    body: {quizId: QUIZ_ID, idempotencyKey: randomUUID()},
  });
  assertFailure(cooldownBlocked, 409, "COOLDOWN_ACTIVE", true);
  assert.deepEqual(Object.keys(cooldownBlocked.body.error.details), [
    "cooldownUntil",
  ]);
  assert.equal(
    typeof cooldownBlocked.body.error.details.cooldownUntil,
    "string"
  );
});
