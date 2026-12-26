/**
 * N4-02 - Assessment service contract tests.
 *
 * Runs against the Firestore emulator in the isolated namespace
 * `demo-networking-n4-service`. Covers checkpoints, quiz start/resume,
 * status reads, revisioned answers, completion/grading, cooldowns, progress,
 * unlock, idempotency, ownership, expiry, concurrency, and deletion races.
 *
 * Prerequisites: Firestore 127.0.0.1:8080 and Auth 127.0.0.1:9099.
 */

const {test, before, after} = require("node:test");
const assert = require("node:assert/strict");
const {createHash, randomUUID} = require("node:crypto");

process.env.FIRESTORE_EMULATOR_HOST =
  process.env.FIRESTORE_EMULATOR_HOST || "127.0.0.1:8080";
process.env.FIREBASE_AUTH_EMULATOR_HOST =
  process.env.FIREBASE_AUTH_EMULATOR_HOST || "127.0.0.1:9099";
process.env.NO_GCE_CHECK = process.env.NO_GCE_CHECK || "true";

const {getApps, initializeApp} = require("firebase-admin/app");
const {getFirestore, Timestamp} = require("firebase-admin/firestore");

const PROJECT_ID = "demo-networking-n4-service";
const VERSION = "v001";
const LESSON_ID = "lesson-01-01";
const LESSON_PENDING_ID = "lesson-01-02";
const LOCKED_LESSON_ID = "lesson-02-01";
const LESSON_QUIZ = "quiz-c01-l01";
const FINAL_QUIZ = "quiz-c01-final";
const LOCKED_FINAL_QUIZ = "quiz-c02-final";

if (getApps().length === 0) {
  initializeApp({projectId: PROJECT_ID});
}

const db = getFirestore();

const {
  submitCheckpointAnswer,
  startQuiz,
  getQuizStatus,
  saveQuizAnswer,
  finishQuiz,
  getStudentProgress,
} = require("../lib/assessment.js");
const {deleteAccountForUser} = require("../lib/delete-account.js");

function key() {
  return randomUUID();
}

function sha256(text) {
  return createHash("sha256").update(text).digest("hex");
}

function idempotencyId(uid, operation, clientKey) {
  return sha256(`${uid}|${operation}|${clientKey}`);
}

function canonicalize(value) {
  if (Array.isArray(value)) {
    return value.map((item) => canonicalize(item));
  }
  if (value && typeof value === "object") {
    const result = {};
    for (const name of Object.keys(value).sort()) {
      result[name] = canonicalize(value[name]);
    }
    return result;
  }
  return value;
}

function requestHash(value) {
  return sha256(JSON.stringify(canonicalize(value)));
}

function localized(en, ar) {
  return {en, ar};
}

function makeQuestion(questionId, suffix) {
  return {
    questionId,
    type: "mcq",
    prompt: localized(`Question ${questionId}`, `سؤال ${questionId}`),
    options: ["a", "b", "c", "d"].map((optionId) => ({
      optionId,
      text: localized(
        `Option ${optionId} ${suffix}`,
        `خيار ${optionId} ${suffix}`
      ),
    })),
    correctOptionId: "a",
    explanation: localized(
      `Explanation ${questionId}`,
      `شرح ${questionId}`
    ),
    difficulty: "easy",
    contentVersion: VERSION,
  };
}

async function seedSeedDocs() {
  const now = Timestamp.fromMillis(1760000000000);
  const entries = [];

  entries.push(["system/publishedContentVersion", {
    contentVersion: VERSION,
    previousContentVersion: null,
    checksum: "n4-test-checksum",
    status: "published",
    publishedAt: now,
    publishedBy: "n4-test",
  }]);
  entries.push([`contentVersions/${VERSION}`, {
    contentVersion: VERSION,
    formatVersion: 1,
    status: "published",
    checksum: "n4-test-checksum",
    publishedAt: now,
  }]);

  const lessons = [
    {lessonId: LESSON_ID, courseId: "course-01", order: 1, checkpointId: "cp-01"},
    {lessonId: LESSON_PENDING_ID, courseId: "course-01", order: 2, checkpointId: "cp-02"},
    {lessonId: LOCKED_LESSON_ID, courseId: "course-02", order: 1, checkpointId: "cp-03"},
  ];
  for (const lesson of lessons) {
    const base =
      `contentVersions/${VERSION}/courses/${lesson.courseId}/lessons/` +
      lesson.lessonId;
    const checkpoint = {
      checkpointId: lesson.checkpointId,
      afterSectionId: "sec-01",
      question: localized(
        `Checkpoint ${lesson.checkpointId}`,
        `نقطة تفتيش ${lesson.checkpointId}`
      ),
      options: [
        {optionId: "a", text: localized("Answer A", "إجابة أ")},
        {optionId: "b", text: localized("Answer B", "إجابة ب")},
      ],
      maxRetries: null,
    };
    entries.push([base, {
      lessonId: lesson.lessonId,
      courseId: lesson.courseId,
      order: lesson.order,
      title: localized(`Lesson ${lesson.lessonId}`, `درس ${lesson.lessonId}`),
      checkpoint,
      status: "approved",
      contentVersion: VERSION,
    }]);
    entries.push([`${base}/private/checkpointKey`, {
      checkpointId: lesson.checkpointId,
      correctOptionId: "a",
      explanation: localized(
        `Checkpoint explanation ${lesson.checkpointId}`,
        `شرح نقطة التفتيش ${lesson.checkpointId}`
      ),
      updatedAt: now,
    }]);
  }

  const quizzes = [
    {
      quizId: LESSON_QUIZ,
      type: "lesson",
      courseId: "course-01",
      lessonId: LESSON_ID,
      order: 1,
      timeLimitMinutes: 15,
      questionCount: 10,
      passingScore: 7,
      bankSize: 12,
      bankCount: 12,
    },
    {
      quizId: FINAL_QUIZ,
      type: "final",
      courseId: "course-01",
      lessonId: null,
      order: 999,
      timeLimitMinutes: 30,
      questionCount: 20,
      passingScore: 14,
      bankSize: 30,
      bankCount: 30,
    },
    {
      quizId: LOCKED_FINAL_QUIZ,
      type: "final",
      courseId: "course-02",
      lessonId: null,
      order: 999,
      timeLimitMinutes: 30,
      questionCount: 20,
      passingScore: 14,
      bankSize: 30,
      bankCount: 30,
    },
  ];

  for (const quiz of quizzes) {
    entries.push([`contentVersions/${VERSION}/quizzes/${quiz.quizId}`, {
      quizId: quiz.quizId,
      type: quiz.type,
      courseId: quiz.courseId,
      lessonId: quiz.lessonId,
      order: quiz.order,
      title: localized(`Quiz ${quiz.quizId}`, `اختبار ${quiz.quizId}`),
      timeLimitMinutes: quiz.timeLimitMinutes,
      questionCount: quiz.questionCount,
      passingScore: quiz.passingScore,
      passingPercent: 70,
      maxAttemptsPerCycle: 3,
      cooldownMinutes: 30,
      bankSize: quiz.bankSize,
      status: "approved",
      contentVersion: VERSION,
    }]);
    entries.push([`contentVersions/${VERSION}/quizBanks/${quiz.quizId}`, {
      quizId: quiz.quizId,
      type: quiz.type,
      courseId: quiz.courseId,
      lessonId: quiz.lessonId,
      questionCount: quiz.bankCount,
      checksum: "n4-bank-checksum",
      updatedAt: now,
    }]);
    for (let index = 1; index <= quiz.bankCount; index += 1) {
      const questionId = quiz.quizId === LESSON_QUIZ ?
        `q${String(index).padStart(3, "0")}` :
        `${quiz.quizId}-q${String(index).padStart(3, "0")}`;
      entries.push([
        `contentVersions/${VERSION}/quizBanks/${quiz.quizId}/questions/` +
        questionId,
        makeQuestion(questionId, quiz.quizId),
      ]);
    }
  }

  for (const [path, data] of entries) {
    await db.doc(path).set(data);
  }
}

async function clearProject() {
  const response = await fetch(
    `http://127.0.0.1:8080/emulator/v1/projects/${PROJECT_ID}/` +
    "databases/(default)/documents",
    {method: "DELETE"}
  );
  assert.equal(
    response.ok,
    true,
    `clear project failed: ${response.status} ${await response.text()}`
  );
}

before(async () => {
  await clearProject();
  await seedSeedDocs();
});

after(async () => {
  await clearProject();
});

let studentSequence = 0;

async function newStudent(label = "student") {
  studentSequence += 1;
  const uid = `n4-${label}-${studentSequence}-${randomUUID().slice(0, 8)}`;
  const now = Timestamp.now();
  await db.doc(`users/${uid}`).set({
    uid,
    email: `${uid}@example.test`,
    displayName: "N4 Student",
    preferredLanguage: "en",
    role: "student",
    status: "active",
    createdAt: now,
    updatedAt: now,
    lastLoginAt: now,
  });
  return uid;
}

async function seedLessonProgress(
  uid,
  lessonId,
  courseId,
  checkpointPassed = true
) {
  const now = Timestamp.now();
  const order = Number(lessonId.endsWith("-02") ? 2 : 1);
  await db.doc(`users/${uid}/lessonProgress/${lessonId}`).set({
    lessonId,
    courseId,
    lessonOrder: order,
    checkpointPassed,
    checkpointPassedAt: checkpointPassed ? now : null,
    checkpointContentVersion: checkpointPassed ? VERSION : null,
    checkpointAnswerCount: checkpointPassed ? 1 : 0,
    isCompleted: false,
    completedAt: null,
    lessonQuizPassed: false,
    lessonQuizBestScore: null,
    lastAttemptId: null,
    contentVersion: VERSION,
    updatedAt: now,
  });
}

async function passCheckpoint(uid) {
  const result = await submitCheckpointAnswer(uid, {
    checkpointId: "cp-01",
    lessonId: LESSON_ID,
    selectedOptionId: "a",
    idempotencyKey: key(),
  });
  assert.equal(result.ok, true, JSON.stringify(result));
  assert.equal(result.data.checkpointPassed, true);
}

async function startAttempt(uid, quizId = LESSON_QUIZ, clientKey = key()) {
  const result = await startQuiz(uid, {
    quizId,
    idempotencyKey: clientKey,
  });
  assert.equal(result.ok, true, JSON.stringify(result));
  return result.data;
}

async function getAttempt(uid, attemptId) {
  const snapshot = await db.doc(`users/${uid}/attempts/${attemptId}`).get();
  assert.equal(snapshot.exists, true);
  return snapshot.data();
}

async function getState(uid, quizId) {
  const snapshot = await db.doc(`users/${uid}/quizState/${quizId}`).get();
  return snapshot.exists ? snapshot.data() : null;
}

async function saveAnswer(
  uid,
  attemptId,
  questionId,
  selectedOptionId,
  expectedRevision,
  clientKey = key()
) {
  return saveQuizAnswer(uid, {
    attemptId,
    questionId,
    selectedOptionId,
    expectedRevision,
    idempotencyKey: clientKey,
  });
}

async function answerMany(uid, attemptId, questionIds, optionId, count) {
  for (let index = 0; index < count; index += 1) {
    const result = await saveAnswer(
      uid,
      attemptId,
      questionIds[index],
      optionId,
      0
    );
    assert.equal(result.ok, true, JSON.stringify(result));
  }
}

async function backdateAttempt(uid, attemptId, quizId = LESSON_QUIZ) {
  const past = Timestamp.fromMillis(Date.now() - 1000);
  await db.doc(`users/${uid}/attempts/${attemptId}`).update({
    deadlineAt: past,
  });
  const stateSnap = await db.doc(`users/${uid}/quizState/${quizId}`).get();
  if (stateSnap.exists && stateSnap.data().activeAttemptId === attemptId) {
    await stateSnap.ref.update({activeDeadlineAt: past});
  }
}

async function setAttemptDeadline(
  uid,
  attemptId,
  quizId = LESSON_QUIZ,
  deadlineAt
) {
  await db.doc(`users/${uid}/attempts/${attemptId}`).update({
    deadlineAt,
  });
  const stateSnap = await db.doc(`users/${uid}/quizState/${quizId}`).get();
  if (stateSnap.exists && stateSnap.data().activeAttemptId === attemptId) {
    await stateSnap.ref.update({activeDeadlineAt: deadlineAt});
  }
}

test("checkpoint grading, retries, idempotency, and version pinning", async () => {
  const uid = await newStudent("checkpoint");
  const key1 = key();
  const request1 = {
    checkpointId: "cp-01",
    lessonId: LESSON_ID,
    selectedOptionId: "b",
    idempotencyKey: key1,
  };

  const wrong = await submitCheckpointAnswer(uid, request1);
  assert.equal(wrong.ok, true);
  assert.deepEqual(Object.keys(wrong.data), [
    "correct", "checkpointPassed", "contentVersion", "explanation",
  ]);
  assert.equal(wrong.data.correct, false);
  assert.equal(wrong.data.checkpointPassed, false);
  assert.equal(wrong.data.contentVersion, VERSION);
  assert.equal(wrong.data.explanation, null);

  const lessonSnap = await db.doc(
    `users/${uid}/lessonProgress/${LESSON_ID}`
  ).get();
  const progress = lessonSnap.data();
  assert.equal(progress.checkpointPassed, false);
  assert.equal(progress.checkpointContentVersion, null);
  assert.equal(progress.checkpointAnswerCount, 1);
  assert.equal(progress.isCompleted, false);
  assert.equal(progress.checkpointPassedAt, null);

  const courseSnap = await db.doc(
    `users/${uid}/courseProgress/course-01`
  ).get();
  assert.equal(courseSnap.exists, true);
  assert.equal(courseSnap.data().status, "unlocked");
  assert.equal(courseSnap.data().unlockSource, "default");

  const quizStates = await db.collection(
    `users/${uid}/quizState`
  ).get();
  assert.equal(quizStates.size, 0, "checkpoint must not touch quizState");

  const idemPath =
    `users/${uid}/idempotency/` +
    idempotencyId(uid, "submitCheckpointAnswer", key1);
  const idem = (await db.doc(idemPath).get()).data();
  assert.equal(idem.operation, "submitCheckpointAnswer");
  assert.equal(idem.requestHash, requestHash(request1));
  assert.deepEqual(idem.response, wrong.data);
  assert.ok(idem.createdAt.toMillis() > 0);
  assert.equal(
    idem.expiresAt.toMillis() - idem.createdAt.toMillis(),
    24 * 60 * 60 * 1000
  );

  const replay = await submitCheckpointAnswer(uid, request1);
  assert.deepEqual(replay, wrong);
  const afterReplay = (await lessonSnap.ref.get()).data();
  assert.equal(afterReplay.checkpointAnswerCount, 1);

  const conflict = await submitCheckpointAnswer(uid, {
    ...request1,
    selectedOptionId: "a",
  });
  assert.deepEqual(conflict, {
    ok: false,
    code: "IDEMPOTENCY_KEY_CONFLICT",
  });

  const key2 = key();
  const correct = await submitCheckpointAnswer(uid, {
    checkpointId: "cp-01",
    lessonId: LESSON_ID,
    selectedOptionId: "a",
    idempotencyKey: key2,
  });
  assert.equal(correct.ok, true);
  assert.equal(correct.data.correct, true);
  assert.equal(correct.data.checkpointPassed, true);
  assert.equal(correct.data.contentVersion, VERSION);
  assert.deepEqual(correct.data.explanation, {
    en: "Checkpoint explanation cp-01",
    ar: "شرح نقطة التفتيش cp-01",
  });

  const passedProgress = (await lessonSnap.ref.get()).data();
  assert.equal(passedProgress.checkpointPassed, true);
  assert.equal(passedProgress.checkpointContentVersion, VERSION);
  assert.equal(passedProgress.checkpointAnswerCount, 2);
  assert.equal(passedProgress.checkpointPassedAt.toMillis() > 0, true);
  assert.equal(passedProgress.isCompleted, false);
  const passedAtMs = passedProgress.checkpointPassedAt.toMillis();

  const afterPass = await submitCheckpointAnswer(uid, {
    checkpointId: "cp-01",
    lessonId: LESSON_ID,
    selectedOptionId: "b",
    idempotencyKey: key(),
  });
  assert.equal(afterPass.ok, true);
  assert.equal(afterPass.data.correct, false);
  assert.equal(afterPass.data.checkpointPassed, true);
  assert.equal(afterPass.data.explanation, null);
  const finalProgress = (await lessonSnap.ref.get()).data();
  assert.equal(finalProgress.checkpointAnswerCount, 3);
  assert.equal(finalProgress.checkpointPassedAt.toMillis(), passedAtMs);
  assert.equal(finalProgress.checkpointContentVersion, VERSION);

  assert.deepEqual(
    await submitCheckpointAnswer(uid, {checkpointId: "cp-01"}),
    {ok: false, code: "INVALID_REQUEST"}
  );
  assert.deepEqual(
    await submitCheckpointAnswer(uid, {
      checkpointId: "cp-01",
      lessonId: LESSON_ID,
      selectedOptionId: "z",
      idempotencyKey: key(),
    }),
    {ok: false, code: "INVALID_REQUEST"}
  );
  assert.deepEqual(
    await submitCheckpointAnswer(uid, {
      checkpointId: "cp-01",
      lessonId: "lesson-01-99",
      selectedOptionId: "a",
      idempotencyKey: key(),
    }),
    {ok: false, code: "NOT_FOUND"}
  );
  assert.deepEqual(
    await submitCheckpointAnswer(uid, {
      checkpointId: "cp-unknown",
      lessonId: LESSON_ID,
      selectedOptionId: "a",
      idempotencyKey: key(),
    }),
    {ok: false, code: "NOT_FOUND"}
  );
});

test("expired idempotency records may be replaced", async () => {
  const uid = await newStudent("expired-idem");
  const clientKey = key();
  const wrong = await submitCheckpointAnswer(uid, {
    checkpointId: "cp-01",
    lessonId: LESSON_ID,
    selectedOptionId: "b",
    idempotencyKey: clientKey,
  });
  assert.equal(wrong.ok, true);

  const ref = db.doc(
    `users/${uid}/idempotency/` +
    idempotencyId(uid, "submitCheckpointAnswer", clientKey)
  );
  await ref.update({
    expiresAt: Timestamp.fromMillis(Date.now() - 1000),
  });

  const correct = await submitCheckpointAnswer(uid, {
    checkpointId: "cp-01",
    lessonId: LESSON_ID,
    selectedOptionId: "a",
    idempotencyKey: clientKey,
  });
  assert.equal(correct.ok, true);
  assert.equal(correct.data.correct, true);
  assert.equal(correct.data.checkpointPassed, true);

  const stored = (await ref.get()).data();
  assert.equal(
    stored.requestHash,
    requestHash({
      checkpointId: "cp-01",
      lessonId: LESSON_ID,
      selectedOptionId: "a",
      idempotencyKey: clientKey,
    })
  );
  assert.deepEqual(stored.response, correct.data);
  assert.ok(stored.expiresAt.toMillis() > Date.now());

  const progress = (await db.doc(
    `users/${uid}/lessonProgress/${LESSON_ID}`
  ).get()).data();
  assert.equal(progress.checkpointAnswerCount, 2);
});

test("checkpoint eligibility, disabled profiles, and tombstones fail closed", async () => {
  const lockedUid = await newStudent("locked-checkpoint");
  const lockedResult = await submitCheckpointAnswer(lockedUid, {
    checkpointId: "cp-03",
    lessonId: LOCKED_LESSON_ID,
    selectedOptionId: "a",
    idempotencyKey: key(),
  });
  assert.deepEqual(lockedResult, {ok: false, code: "FORBIDDEN"});

  const disabledUid = await newStudent("disabled");
  await db.doc(`users/${disabledUid}`).update({status: "disabled"});
  assert.deepEqual(
    await submitCheckpointAnswer(disabledUid, {
      checkpointId: "cp-01",
      lessonId: LESSON_ID,
      selectedOptionId: "a",
      idempotencyKey: key(),
    }),
    {ok: false, code: "FORBIDDEN"}
  );
  assert.deepEqual(
    await getStudentProgress(disabledUid),
    {ok: false, code: "FORBIDDEN"}
  );

  const missingUid = `n4-missing-${randomUUID()}`;
  assert.deepEqual(
    await getStudentProgress(missingUid),
    {ok: false, code: "FORBIDDEN"}
  );

  const tombstoneUid = await newStudent("tombstone");
  await db.doc(`accountTombstones/${tombstoneUid}`).set({
    uid: tombstoneUid,
    status: "deleted",
    requestedAt: Timestamp.now(),
    deletedAt: Timestamp.now(),
    authDeletedAt: null,
    purgedAt: null,
    purgeAfter: Timestamp.fromMillis(Date.now() + 86400000),
    reason: "userRequest",
    requestId: randomUUID(),
  });

  const forbiddenCases = [
    submitCheckpointAnswer(tombstoneUid, {
      checkpointId: "cp-01",
      lessonId: LESSON_ID,
      selectedOptionId: "a",
      idempotencyKey: key(),
    }),
    startQuiz(tombstoneUid, {
      quizId: LESSON_QUIZ,
      idempotencyKey: key(),
    }),
    getQuizStatus(tombstoneUid, {quizId: LESSON_QUIZ}),
    saveQuizAnswer(tombstoneUid, {
      attemptId: "attempt-any",
      questionId: "q001",
      selectedOptionId: "a",
      expectedRevision: 0,
      idempotencyKey: key(),
    }),
    finishQuiz(tombstoneUid, {
      attemptId: "attempt-any",
      idempotencyKey: key(),
    }),
    getStudentProgress(tombstoneUid),
  ];
  for (const result of await Promise.all(forbiddenCases)) {
    assert.deepEqual(result, {ok: false, code: "FORBIDDEN"});
  }
});

test("startQuiz gate, draw size, fixed resume, status, and ownership", async () => {
  const uid = await newStudent("start");
  const startKey = key();
  const beforeCheckpoint = await startQuiz(uid, {
    quizId: LESSON_QUIZ,
    idempotencyKey: startKey,
  });
  assert.deepEqual(beforeCheckpoint, {ok: false, code: "FORBIDDEN"});
  assert.equal(
    (await db.collection(`users/${uid}/attempts`).get()).size,
    0
  );

  await seedLessonProgress(uid, LESSON_ID, "course-01", true);
  const started = await startAttempt(uid, LESSON_QUIZ, startKey);
  assert.deepEqual(Object.keys(started), [
    "attemptId", "quizId", "questionCount", "startedAt", "deadlineAt",
    "status", "question",
  ]);
  assert.equal(started.quizId, LESSON_QUIZ);
  assert.equal(started.questionCount, 10, "draw size must not be bank size");
  assert.equal(started.status, "active");
  assert.equal(started.question.questionIndex, 0);
  assert.deepEqual(Object.keys(started.question), [
    "questionIndex", "questionId", "type", "prompt", "options",
  ]);
  assert.equal(started.question.type, "mcq");
  assert.deepEqual(Object.keys(started.question.prompt), ["en", "ar"]);
  assert.ok(started.question.options.length >= 2);
  for (const option of started.question.options) {
    assert.deepEqual(Object.keys(option), ["optionId", "text"]);
    assert.deepEqual(Object.keys(option.text), ["en", "ar"]);
  }
  const serialized = JSON.stringify(started);
  assert.equal(serialized.includes("correctOptionId"), false);
  assert.equal(serialized.includes("explanation"), false);
  assert.equal(
    Date.parse(started.deadlineAt) - Date.parse(started.startedAt),
    15 * 60 * 1000
  );

  const attempt = await getAttempt(uid, started.attemptId);
  assert.equal(attempt.questionCount, 10);
  assert.equal(attempt.passingScore, 7);
  assert.equal(attempt.draw.questionIds.length, 10);
  assert.equal(new Set(attempt.draw.questionIds).size, 10);
  for (const questionId of attempt.draw.questionIds) {
    assert.match(questionId, /^q\d{3}$/);
    assert.equal(attempt.draw.optionOrder[questionId].length, 4);
  }
  assert.equal(
    attempt.draw.questionIds[0],
    started.question.questionId
  );
  assert.equal(attempt.deadlineAt.toMillis(), Date.parse(started.deadlineAt));

  const state = await getState(uid, LESSON_QUIZ);
  assert.equal(state.activeAttemptId, started.attemptId);
  assert.equal(state.activeDeadlineAt.toMillis(), attempt.deadlineAt.toMillis());
  assert.equal(state.cycleAttemptsUsed, 1);
  assert.equal(state.cycleNumber, 1);
  assert.equal(state.totalAttempts, 1);
  assert.equal(state.cooldownUntil, null);
  assert.equal(state.passedAt, null);

  const idem = (await db.doc(
    `users/${uid}/idempotency/` +
    idempotencyId(uid, "startQuiz", startKey)
  ).get()).data();
  assert.equal(idem.operation, "startQuiz");
  assert.deepEqual(idem.response, started);

  const resumed = await startAttempt(uid, LESSON_QUIZ, key());
  assert.equal(resumed.attemptId, started.attemptId);
  assert.equal(resumed.startedAt, started.startedAt);
  assert.equal(resumed.deadlineAt, started.deadlineAt);
  assert.equal(resumed.questionCount, 10);
  assert.equal(resumed.question.questionId, started.question.questionId);
  assert.deepEqual(
    resumed.question.options.map((option) => option.optionId),
    attempt.draw.optionOrder[started.question.questionId]
  );
  const attemptsSnap = await db.collection(`users/${uid}/attempts`).get();
  assert.equal(attemptsSnap.size, 1);
  const stateAfterResume = await getState(uid, LESSON_QUIZ);
  assert.equal(stateAfterResume.totalAttempts, 1);
  assert.equal(stateAfterResume.cycleAttemptsUsed, 1);
  assert.equal(stateAfterResume.activeAttemptId, started.attemptId);

  const replay = await startQuiz(uid, {
    quizId: LESSON_QUIZ,
    idempotencyKey: startKey,
  });
  assert.equal(replay.ok, true);
  assert.deepEqual(replay.data, started);

  assert.deepEqual(
    await startQuiz(uid, {
      quizId: LESSON_QUIZ,
      idempotencyKey: startKey,
    }).then(async (same) => {
      assert.equal(same.ok, true);
      return startQuiz(uid, {
        quizId: FINAL_QUIZ,
        idempotencyKey: startKey,
      });
    }),
    {ok: false, code: "IDEMPOTENCY_KEY_CONFLICT"}
  );

  const idemCountBefore = (await db.collection(`users/${uid}/idempotency`).get()).size;
  const status = await getQuizStatus(uid, {
    quizId: LESSON_QUIZ,
    questionIndex: "9",
  });
  assert.equal(status.ok, true);
  assert.deepEqual(Object.keys(status.data), [
    "attemptId", "quizId", "status", "deadlineAt", "question",
    "acknowledgedAnswer",
  ]);
  assert.equal(status.data.attemptId, started.attemptId);
  assert.equal(status.data.status, "active");
  assert.equal(status.data.question.questionIndex, 9);
  assert.equal(
    status.data.question.questionId,
    attempt.draw.questionIds[9]
  );
  assert.equal(status.data.acknowledgedAnswer, null);
  assert.deepEqual(
    status.data.question.options.map((option) => option.optionId),
    attempt.draw.optionOrder[attempt.draw.questionIds[9]]
  );

  const statusDefault = await getQuizStatus(uid, {
    quizId: LESSON_QUIZ,
    uid: "another-user",
    role: "admin",
  });
  assert.equal(statusDefault.ok, true);
  assert.equal(statusDefault.data.attemptId, started.attemptId);
  assert.equal(statusDefault.data.question.questionIndex, 0);

  const idemCountAfter = (await db.collection(`users/${uid}/idempotency`).get()).size;
  assert.equal(idemCountAfter, idemCountBefore);

  for (const badIndex of ["10", "-1", "abc", "1.5"]) {
    assert.deepEqual(
      await getQuizStatus(uid, {
        quizId: LESSON_QUIZ,
        questionIndex: badIndex,
      }),
      {ok: false, code: "INVALID_REQUEST"}
    );
  }
  assert.deepEqual(
    await getQuizStatus(uid, {}),
    {ok: false, code: "INVALID_REQUEST"}
  );
  assert.deepEqual(
    await getQuizStatus(uid, {quizId: "quiz-unknown"}),
    {ok: false, code: "NOT_FOUND"}
  );

  assert.deepEqual(
    await startQuiz(uid, {
      quizId: LOCKED_FINAL_QUIZ,
      idempotencyKey: key(),
    }),
    {ok: false, code: "FORBIDDEN"}
  );
  assert.deepEqual(
    await startQuiz(uid, {
      quizId: LESSON_QUIZ,
      idempotencyKey: key(),
      uid: "someone-else",
    }),
    {ok: false, code: "INVALID_REQUEST"}
  );
  for (const invalidKey of [
    "not-a-uuid",
    "00000000-0000-0000-0000-000000000000",
    "6ba7b810-9dad-11d1-80b4-00c04fd430c8",
  ]) {
    assert.deepEqual(
      await startQuiz(uid, {
        quizId: LESSON_QUIZ,
        idempotencyKey: invalidKey,
      }),
      {ok: false, code: "INVALID_REQUEST"}
    );
  }
  assert.deepEqual(
    await startQuiz(uid, {
      quizId: "quiz-unknown",
      idempotencyKey: key(),
    }),
    {ok: false, code: "NOT_FOUND"}
  );

  const otherUid = await newStudent("other-owner");
  assert.deepEqual(
    await saveQuizAnswer(otherUid, {
      attemptId: started.attemptId,
      questionId: attempt.draw.questionIds[0],
      selectedOptionId: "a",
      expectedRevision: 0,
      idempotencyKey: key(),
    }),
    {ok: false, code: "NOT_FOUND"}
  );
  assert.deepEqual(
    await finishQuiz(otherUid, {
      attemptId: started.attemptId,
      idempotencyKey: key(),
    }),
    {ok: false, code: "NOT_FOUND"}
  );

  const forgedId = `forged-${randomUUID()}`;
  const now = Timestamp.now();
  await db.doc(`users/${otherUid}/attempts/${forgedId}`).set({
    attemptId: forgedId,
    uid,
    quizId: LESSON_QUIZ,
    type: "lesson",
    courseId: "course-01",
    lessonId: LESSON_ID,
    contentVersion: VERSION,
    attemptNumberInCycle: 1,
    cycleNumber: 1,
    status: "active",
    startedAt: now,
    deadlineAt: Timestamp.fromMillis(Date.now() + 600000),
    timeLimitMinutes: 15,
    questionCount: 10,
    passingScore: 7,
    draw: {questionIds: ["q001"], optionOrder: {q001: ["a", "b"]}},
    answers: {},
    answeredCount: 0,
  });
  await db.doc(`users/${otherUid}/quizState/${LESSON_QUIZ}`).set({
    quizId: LESSON_QUIZ,
    courseId: "course-01",
    lessonId: LESSON_ID,
    type: "lesson",
    activeAttemptId: forgedId,
    activeDeadlineAt: now,
    cycleAttemptsUsed: 1,
    cycleNumber: 1,
    totalAttempts: 1,
  });
  assert.deepEqual(
    await saveQuizAnswer(otherUid, {
      attemptId: forgedId,
      questionId: "q001",
      selectedOptionId: "a",
      expectedRevision: 0,
      idempotencyKey: key(),
    }),
    {ok: false, code: "FORBIDDEN"}
  );
  assert.deepEqual(
    await finishQuiz(otherUid, {
      attemptId: forgedId,
      idempotencyKey: key(),
    }),
    {ok: false, code: "FORBIDDEN"}
  );
  assert.deepEqual(
    await getQuizStatus(otherUid, {quizId: LESSON_QUIZ}),
    {ok: false, code: "FORBIDDEN"}
  );
});

test("saveQuizAnswer revisions, conflict details, deadline, and idempotency", async () => {
  const uid = await newStudent("save");
  await seedLessonProgress(uid, LESSON_ID, "course-01", true);
  const started = await startAttempt(uid);
  const attempt = await getAttempt(uid, started.attemptId);
  const drawIds = attempt.draw.questionIds;
  const qid = drawIds[0];
  const saveKey = key();
  const saveRequest = {
    attemptId: started.attemptId,
    questionId: qid,
    selectedOptionId: "a",
    expectedRevision: 0,
    idempotencyKey: saveKey,
  };

  const first = await saveQuizAnswer(uid, saveRequest);
  assert.equal(first.ok, true);
  assert.deepEqual(Object.keys(first.data), [
    "attemptId", "questionId", "selectedOptionId", "answerRevision",
    "savedAt",
  ]);
  assert.equal(first.data.answerRevision, 1);
  assert.equal(first.data.selectedOptionId, "a");
  assert.equal(first.data.attemptId, started.attemptId);
  assert.equal(first.data.questionId, qid);
  assert.ok(Date.parse(first.data.savedAt) > 0);

  const idem = (await db.doc(
    `users/${uid}/idempotency/` +
    idempotencyId(uid, "saveQuizAnswer", saveKey)
  ).get()).data();
  assert.equal(idem.requestHash, requestHash(saveRequest));
  assert.deepEqual(idem.response, first.data);

  const storedAfterFirst = await getAttempt(uid, started.attemptId);
  assert.equal(storedAfterFirst.saveCount, 1);
  assert.equal(storedAfterFirst.answeredCount, 1);
  assert.equal(storedAfterFirst.answers[qid].selectedOptionId, "a");
  assert.equal(storedAfterFirst.answers[qid].answerRevision, 1);
  assert.equal(
    storedAfterFirst.answers[qid].savedAt.toMillis(),
    Date.parse(first.data.savedAt)
  );

  const status = await getQuizStatus(uid, {
    quizId: LESSON_QUIZ,
    questionIndex: "0",
  });
  assert.equal(status.ok, true);
  assert.deepEqual(status.data.acknowledgedAnswer, {
    selectedOptionId: "a",
    answerRevision: 1,
    savedAt: first.data.savedAt,
  });

  const replay = await saveQuizAnswer(uid, saveRequest);
  assert.deepEqual(replay, first);
  const storedAfterReplay = await getAttempt(uid, started.attemptId);
  assert.equal(storedAfterReplay.saveCount, 1);

  assert.deepEqual(
    await saveQuizAnswer(uid, {
      ...saveRequest,
      selectedOptionId: "b",
    }),
    {ok: false, code: "IDEMPOTENCY_KEY_CONFLICT"}
  );

  const stale = await saveAnswer(uid, started.attemptId, qid, "b", 0);
  assert.deepEqual(stale, {
    ok: false,
    code: "ANSWER_REVISION_CONFLICT",
    details: {
      currentAnswer: {
        selectedOptionId: "a",
        answerRevision: 1,
        savedAt: first.data.savedAt,
      },
      currentRevision: 1,
    },
  });
  const storedAfterStale = await getAttempt(uid, started.attemptId);
  assert.equal(storedAfterStale.answers[qid].selectedOptionId, "a");
  assert.equal(storedAfterStale.answers[qid].answerRevision, 1);
  assert.equal(storedAfterStale.saveCount, 1);

  const second = await saveAnswer(uid, started.attemptId, qid, "b", 1);
  assert.equal(second.ok, true);
  assert.equal(second.data.answerRevision, 2);
  assert.equal(second.data.selectedOptionId, "b");
  const storedAfterSecond = await getAttempt(uid, started.attemptId);
  assert.equal(storedAfterSecond.answers[qid].selectedOptionId, "b");
  assert.equal(storedAfterSecond.answers[qid].answerRevision, 2);
  assert.equal(storedAfterSecond.saveCount, 2);
  assert.equal(storedAfterSecond.answeredCount, 1);

  const staleAgain = await saveAnswer(uid, started.attemptId, qid, "c", 1);
  assert.equal(staleAgain.ok, false);
  assert.equal(staleAgain.code, "ANSWER_REVISION_CONFLICT");
  assert.equal(staleAgain.details.currentRevision, 2);
  assert.equal(
    staleAgain.details.currentAnswer.selectedOptionId,
    "b"
  );

  const secondQuestion = drawIds[1];
  const secondQuestionResult = await saveAnswer(
    uid,
    started.attemptId,
    secondQuestion,
    "c",
    0
  );
  assert.equal(secondQuestionResult.ok, true);
  assert.equal(secondQuestionResult.data.answerRevision, 1);
  assert.equal(
    (await getAttempt(uid, started.attemptId)).answeredCount,
    2
  );

  const notDrawn = ["q001", "q002", "q003", "q004", "q005", "q006",
    "q007", "q008", "q009", "q010", "q011", "q012"]
    .find((questionId) => !drawIds.includes(questionId));
  assert.ok(notDrawn);
  assert.deepEqual(
    await saveAnswer(uid, started.attemptId, notDrawn, "a", 0),
    {ok: false, code: "INVALID_REQUEST"}
  );
  assert.deepEqual(
    await saveAnswer(uid, started.attemptId, drawIds[2], "z", 0),
    {ok: false, code: "INVALID_REQUEST"}
  );
  assert.deepEqual(
    await saveAnswer(uid, "missing-attempt", qid, "a", 0),
    {ok: false, code: "NOT_FOUND"}
  );
  assert.deepEqual(
    await saveQuizAnswer(uid, {
      attemptId: started.attemptId,
      questionId: qid,
      selectedOptionId: "a",
      expectedRevision: -1,
      idempotencyKey: key(),
    }),
    {ok: false, code: "INVALID_REQUEST"}
  );

  await backdateAttempt(uid, started.attemptId);
  assert.deepEqual(
    await saveAnswer(uid, started.attemptId, drawIds[2], "a", 0),
    {ok: false, code: "STATE_CONFLICT"}
  );
  const storedAfterDeadline = await getAttempt(uid, started.attemptId);
  assert.equal(storedAfterDeadline.saveCount, 3);
  assert.equal(storedAfterDeadline.answeredCount, 2);
});

test("finishQuiz grades acknowledged answers, updates progress, and replays", async () => {
  const uid = await newStudent("finish-pass");
  await passCheckpoint(uid);
  const started = await startAttempt(uid);
  const attempt = await getAttempt(uid, started.attemptId);
  const drawIds = attempt.draw.questionIds;

  await answerMany(uid, started.attemptId, drawIds, "a", 7);
  const wrong = await saveAnswer(
    uid,
    started.attemptId,
    drawIds[7],
    "b",
    0
  );
  assert.equal(wrong.ok, true);

  const finishKey = key();
  const finishRequest = {
    attemptId: started.attemptId,
    idempotencyKey: finishKey,
  };
  const finished = await finishQuiz(uid, finishRequest);
  assert.equal(finished.ok, true);
  assert.deepEqual(Object.keys(finished.data), [
    "attemptId", "quizId", "status", "correctCount", "questionCount",
    "scorePercent", "passed", "finalizedAt", "review",
  ]);
  assert.equal(finished.data.attemptId, started.attemptId);
  assert.equal(finished.data.quizId, LESSON_QUIZ);
  assert.equal(finished.data.status, "finalized");
  assert.equal(finished.data.correctCount, 7);
  assert.equal(finished.data.questionCount, 10);
  assert.equal(finished.data.scorePercent, 70);
  assert.equal(finished.data.passed, true);
  assert.ok(Date.parse(finished.data.finalizedAt) > 0);
  assert.equal(finished.data.review.length, 10);

  for (let index = 0; index < 10; index += 1) {
    const item = finished.data.review[index];
    assert.deepEqual(Object.keys(item), [
      "questionId", "selectedOptionId", "correctOptionId", "isCorrect",
      "explanation",
    ]);
    assert.equal(item.questionId, drawIds[index]);
    assert.equal(item.correctOptionId, "a");
    assert.deepEqual(Object.keys(item.explanation), ["en", "ar"]);
    if (index < 7) {
      assert.equal(item.selectedOptionId, "a");
      assert.equal(item.isCorrect, true);
    } else if (index === 7) {
      assert.equal(item.selectedOptionId, "b");
      assert.equal(item.isCorrect, false);
    } else {
      assert.equal(item.selectedOptionId, null);
      assert.equal(item.isCorrect, false);
    }
  }

  const storedAttempt = await getAttempt(uid, started.attemptId);
  assert.equal(storedAttempt.status, "finalized");
  assert.equal(storedAttempt.correctCount, 7);
  assert.equal(storedAttempt.scorePercent, 70);
  assert.equal(storedAttempt.passed, true);
  assert.equal(storedAttempt.gradingVersion, "g1");
  assert.equal(storedAttempt.finalizeIdempotencyKey, finishKey);
  assert.equal(storedAttempt.finalizedAt.toMillis(),
    Date.parse(finished.data.finalizedAt));
  assert.equal(storedAttempt.gradedAt.toMillis(),
    Date.parse(finished.data.finalizedAt));
  assert.equal(storedAttempt.review.length, 10);

  const state = await getState(uid, LESSON_QUIZ);
  assert.equal(state.activeAttemptId, null);
  assert.equal(state.activeDeadlineAt, null);
  assert.equal(state.bestCorrectCount, 7);
  assert.equal(state.bestScorePercent, 70);
  assert.equal(state.totalAttempts, 1);
  assert.equal(state.cycleAttemptsUsed, 0);
  assert.equal(state.cycleNumber, 1);
  assert.equal(state.cooldownUntil, null);
  assert.equal(state.cooldownReason, null);
  assert.equal(state.passedAt.toMillis(), Date.parse(finished.data.finalizedAt));

  const lessonProgress = (await db.doc(
    `users/${uid}/lessonProgress/${LESSON_ID}`
  ).get()).data();
  assert.equal(lessonProgress.checkpointPassed, true);
  assert.equal(lessonProgress.checkpointContentVersion, VERSION);
  assert.equal(lessonProgress.lessonQuizPassed, true);
  assert.equal(lessonProgress.lessonQuizBestScore, 7);
  assert.equal(lessonProgress.lastAttemptId, started.attemptId);
  assert.equal(lessonProgress.isCompleted, true);
  assert.equal(
    lessonProgress.completedAt.toMillis(),
    Date.parse(finished.data.finalizedAt)
  );

  const progress = await getStudentProgress(uid);
  assert.equal(progress.ok, true);
  assert.deepEqual(Object.keys(progress.data), [
    "courses", "lessons", "quizzes",
  ]);
  const courseEntry = progress.data.courses.find(
    (item) => item.courseId === "course-01"
  );
  assert.deepEqual(Object.keys(courseEntry), [
    "courseId", "order", "status", "unlockedAt", "unlockSource",
    "completedAt", "finalPassedAt", "finalBestScore", "finalBestTotal",
    "contentVersion", "updatedAt",
  ]);
  assert.equal(courseEntry.status, "unlocked");
  assert.equal(courseEntry.unlockSource, "default");

  assert.equal(progress.data.lessons.length, 1);
  const lessonEntry = progress.data.lessons[0];
  assert.deepEqual(Object.keys(lessonEntry), [
    "lessonId", "courseId", "lessonOrder", "checkpointPassed",
    "checkpointPassedAt", "checkpointContentVersion", "isCompleted",
    "completedAt", "lessonQuizPassed", "lessonQuizBestScore",
    "lastAttemptId", "contentVersion", "updatedAt",
  ]);
  assert.equal(lessonEntry.lessonId, LESSON_ID);
  assert.equal(lessonEntry.checkpointPassed, true);
  assert.equal(lessonEntry.checkpointContentVersion, VERSION);
  assert.equal(lessonEntry.isCompleted, true);
  assert.equal(lessonEntry.lessonQuizPassed, true);
  assert.equal(lessonEntry.lessonQuizBestScore, 7);
  assert.equal(lessonEntry.lastAttemptId, started.attemptId);
  assert.equal(
    lessonEntry.completedAt,
    finished.data.finalizedAt
  );

  assert.equal(progress.data.quizzes.length, 1);
  const quizEntry = progress.data.quizzes[0];
  assert.deepEqual(Object.keys(quizEntry), [
    "quizId", "cycleNumber", "cycleAttemptsUsed", "cooldownUntil",
    "bestCorrectCount", "bestScorePercent", "totalAttempts", "passedAt",
    "updatedAt",
  ]);
  assert.equal(quizEntry.quizId, LESSON_QUIZ);
  assert.equal(quizEntry.cycleNumber, 1);
  assert.equal(quizEntry.cycleAttemptsUsed, 0);
  assert.equal(quizEntry.cooldownUntil, null);
  assert.equal(quizEntry.bestCorrectCount, 7);
  assert.equal(quizEntry.bestScorePercent, 70);
  assert.equal(quizEntry.totalAttempts, 1);
  assert.equal(quizEntry.passedAt, finished.data.finalizedAt);

  const idem = (await db.doc(
    `users/${uid}/idempotency/` +
    idempotencyId(uid, "finishQuiz", finishKey)
  ).get()).data();
  assert.equal(idem.requestHash, requestHash(finishRequest));
  assert.deepEqual(idem.response, finished.data);

  const replay = await finishQuiz(uid, finishRequest);
  assert.deepEqual(replay, finished);

  const expiredRef = db.doc(
    `users/${uid}/idempotency/` +
    idempotencyId(uid, "finishQuiz", finishKey)
  );
  await expiredRef.update({
    expiresAt: Timestamp.fromMillis(Date.now() - 1000),
  });
  const afterExpiry = await finishQuiz(uid, finishRequest);
  assert.deepEqual(afterExpiry, finished);
  const refreshedIdem = (await expiredRef.get()).data();
  assert.ok(refreshedIdem.expiresAt.toMillis() > Date.now());
  assert.deepEqual(refreshedIdem.response, finished.data);

  const freshKeyResult = await finishQuiz(uid, {
    attemptId: started.attemptId,
    idempotencyKey: key(),
  });
  assert.deepEqual(freshKeyResult, finished);

  const storedAfterRetries = await getAttempt(uid, started.attemptId);
  assert.equal(
    storedAfterRetries.finalizedAt.toMillis(),
    storedAttempt.finalizedAt.toMillis()
  );
  assert.equal(storedAfterRetries.updatedAt.toMillis(),
    storedAttempt.updatedAt.toMillis());
  assert.deepEqual(storedAfterRetries.review, storedAttempt.review);
  const stateAfterRetries = await getState(uid, LESSON_QUIZ);
  assert.equal(stateAfterRetries.totalAttempts, 1);
  assert.equal(
    stateAfterRetries.passedAt.toMillis(),
    state.passedAt.toMillis()
  );
  assert.equal(
    (await db.doc(`users/${uid}/lessonProgress/${LESSON_ID}`).get())
      .data().completedAt.toMillis(),
    lessonProgress.completedAt.toMillis()
  );

  assert.deepEqual(
    await finishQuiz(uid, {
      attemptId: "another-attempt",
      idempotencyKey: finishKey,
    }),
    {ok: false, code: "IDEMPOTENCY_KEY_CONFLICT"}
  );
  assert.deepEqual(
    await finishQuiz(uid, {
      attemptId: "missing-attempt",
      idempotencyKey: key(),
    }),
    {ok: false, code: "NOT_FOUND"}
  );
  assert.deepEqual(
    await finishQuiz(uid, {attemptId: started.attemptId}),
    {ok: false, code: "INVALID_REQUEST"}
  );

  const voidUid = await newStudent("void");
  const voidId = `void-${randomUUID()}`;
  await db.doc(`users/${voidUid}/attempts/${voidId}`).set({
    attemptId: voidId,
    uid: voidUid,
    quizId: LESSON_QUIZ,
    type: "lesson",
    courseId: "course-01",
    lessonId: LESSON_ID,
    contentVersion: VERSION,
    status: "void",
    startedAt: Timestamp.now(),
    deadlineAt: Timestamp.fromMillis(Date.now() + 600000),
    draw: {questionIds: ["q001"], optionOrder: {q001: ["a", "b"]}},
    answers: {},
  });
  assert.deepEqual(
    await finishQuiz(voidUid, {
      attemptId: voidId,
      idempotencyKey: key(),
    }),
    {ok: false, code: "STATE_CONFLICT"}
  );
});

test("failing attempts, cooldown, cycle rollover, and best-score monotonicity", async () => {
  const uid = await newStudent("cooldown");
  await seedLessonProgress(uid, LESSON_ID, "course-01", true);

  const attempt1 = await startAttempt(uid);
  const draw1 = (await getAttempt(uid, attempt1.attemptId)).draw.questionIds;
  await answerMany(uid, attempt1.attemptId, draw1, "a", 6);
  const fail1 = await finishQuiz(uid, {
    attemptId: attempt1.attemptId,
    idempotencyKey: key(),
  });
  assert.equal(fail1.ok, true);
  assert.equal(fail1.data.passed, false);
  assert.equal(fail1.data.correctCount, 6);
  assert.equal(fail1.data.scorePercent, 60);

  let state = await getState(uid, LESSON_QUIZ);
  assert.equal(state.cycleAttemptsUsed, 1);
  assert.equal(state.totalAttempts, 1);
  assert.equal(state.bestCorrectCount, 6);
  assert.equal(state.bestScorePercent, 60);
  assert.equal(state.cooldownUntil, null);
  assert.equal(state.passedAt, null);
  let lesson = (await db.doc(
    `users/${uid}/lessonProgress/${LESSON_ID}`
  ).get()).data();
  assert.equal(lesson.lessonQuizPassed, false);
  assert.equal(lesson.isCompleted, false);
  assert.equal(lesson.completedAt, null);
  assert.equal(lesson.lessonQuizBestScore, 6);

  const attempt2 = await startAttempt(uid);
  const fail2 = await finishQuiz(uid, {
    attemptId: attempt2.attemptId,
    idempotencyKey: key(),
  });
  assert.equal(fail2.ok, true);
  assert.equal(fail2.data.passed, false);
  assert.equal(fail2.data.correctCount, 0);
  state = await getState(uid, LESSON_QUIZ);
  assert.equal(state.cycleAttemptsUsed, 2);
  assert.equal(state.totalAttempts, 2);
  assert.equal(state.bestCorrectCount, 6);
  assert.equal(state.bestScorePercent, 60);
  assert.equal(state.cooldownUntil, null);

  const attempt3 = await startAttempt(uid);
  const draw3 = (await getAttempt(uid, attempt3.attemptId)).draw.questionIds;
  await answerMany(uid, attempt3.attemptId, draw3, "a", 1);
  const fail3 = await finishQuiz(uid, {
    attemptId: attempt3.attemptId,
    idempotencyKey: key(),
  });
  assert.equal(fail3.ok, true);
  assert.equal(fail3.data.passed, false);
  state = await getState(uid, LESSON_QUIZ);
  assert.equal(state.cycleAttemptsUsed, 3);
  assert.equal(state.totalAttempts, 3);
  assert.equal(state.bestCorrectCount, 6);
  assert.equal(state.bestScorePercent, 60);
  assert.equal(state.cooldownReason, "threeFailures");
  assert.equal(
    state.cooldownUntil.toMillis() - state.updatedAt.toMillis(),
    30 * 60 * 1000
  );
  const cooldownIso = state.cooldownUntil.toDate().toISOString();

  const blocked = await startQuiz(uid, {
    quizId: LESSON_QUIZ,
    idempotencyKey: key(),
  });
  assert.deepEqual(blocked, {
    ok: false,
    code: "COOLDOWN_ACTIVE",
    details: {cooldownUntil: cooldownIso},
  });
  assert.equal(
    (await db.collection(`users/${uid}/attempts`).get()).size,
    3
  );
  assert.equal((await getState(uid, LESSON_QUIZ)).totalAttempts, 3);
  assert.equal((await getState(uid, LESSON_QUIZ)).cycleNumber, 1);

  await db.doc(`users/${uid}/quizState/${LESSON_QUIZ}`).update({
    cooldownUntil: Timestamp.fromMillis(Date.now() - 5000),
  });
  const attempt4 = await startAttempt(uid);
  state = await getState(uid, LESSON_QUIZ);
  assert.equal(state.cycleNumber, 2);
  assert.equal(state.cycleAttemptsUsed, 1);
  assert.equal(state.totalAttempts, 4);
  assert.equal(state.cooldownUntil, null);
  assert.equal(state.cooldownReason, null);
  assert.equal(state.passedAt, null);
  const attempt4Doc = await getAttempt(uid, attempt4.attemptId);
  assert.equal(attempt4Doc.cycleNumber, 2);
  assert.equal(attempt4Doc.attemptNumberInCycle, 1);

  const draw4 = attempt4Doc.draw.questionIds;
  await answerMany(uid, attempt4.attemptId, draw4, "a", 7);
  const pass4 = await finishQuiz(uid, {
    attemptId: attempt4.attemptId,
    idempotencyKey: key(),
  });
  assert.equal(pass4.ok, true);
  assert.equal(pass4.data.passed, true);
  assert.equal(pass4.data.correctCount, 7);
  state = await getState(uid, LESSON_QUIZ);
  assert.equal(state.cycleAttemptsUsed, 0);
  assert.equal(state.totalAttempts, 4);
  assert.equal(state.bestCorrectCount, 7);
  assert.equal(state.bestScorePercent, 70);
  assert.equal(state.cooldownUntil, null);
  assert.ok(state.passedAt !== null);
  lesson = (await db.doc(
    `users/${uid}/lessonProgress/${LESSON_ID}`
  ).get()).data();
  assert.equal(lesson.lessonQuizPassed, true);
  assert.equal(lesson.lessonQuizBestScore, 7);
  assert.equal(lesson.isCompleted, true);
  assert.ok(lesson.completedAt !== null);
});

test("final pass completes the course, unlocks only the next course, and stays monotonic", async () => {
  const uid = await newStudent("final");
  assert.deepEqual(
    await startQuiz(uid, {
      quizId: LOCKED_FINAL_QUIZ,
      idempotencyKey: key(),
    }),
    {ok: false, code: "FORBIDDEN"}
  );

  const first = await startAttempt(uid, FINAL_QUIZ);
  assert.equal(first.questionCount, 20);
  assert.equal(
    Date.parse(first.deadlineAt) - Date.parse(first.startedAt),
    30 * 60 * 1000
  );
  const firstDoc = await getAttempt(uid, first.attemptId);
  assert.equal(firstDoc.questionCount, 20);
  assert.equal(firstDoc.passingScore, 14);
  assert.equal(firstDoc.draw.questionIds.length, 20);
  assert.equal(firstDoc.draw.questionIds[0], first.question.questionId);

  let course1 = (await db.doc(
    `users/${uid}/courseProgress/course-01`
  ).get()).data();
  assert.equal(course1.status, "unlocked");
  assert.equal(course1.unlockSource, "default");
  assert.equal(
    (await db.doc(`users/${uid}/courseProgress/course-02`).get()).exists,
    false
  );

  await answerMany(uid, first.attemptId, firstDoc.draw.questionIds, "a", 13);
  const failed = await finishQuiz(uid, {
    attemptId: first.attemptId,
    idempotencyKey: key(),
  });
  assert.equal(failed.ok, true);
  assert.equal(failed.data.passed, false);
  assert.equal(failed.data.correctCount, 13);
  assert.equal(failed.data.scorePercent, 65);
  assert.equal(failed.data.questionCount, 20);

  course1 = (await db.doc(
    `users/${uid}/courseProgress/course-01`
  ).get()).data();
  assert.equal(course1.status, "unlocked");
  assert.equal(course1.completedAt, null);
  assert.equal(course1.finalPassedAt, null);
  assert.equal(course1.finalBestScore, null);
  assert.equal(
    (await db.doc(`users/${uid}/courseProgress/course-02`).get()).exists,
    false
  );
  let finalState = await getState(uid, FINAL_QUIZ);
  assert.equal(finalState.cycleAttemptsUsed, 1);
  assert.equal(finalState.totalAttempts, 1);
  assert.equal(finalState.bestCorrectCount, 13);
  assert.equal(finalState.bestScorePercent, 65);
  assert.equal(finalState.passedAt, null);

  const second = await startAttempt(uid, FINAL_QUIZ);
  const secondDoc = await getAttempt(uid, second.attemptId);
  assert.equal(second.questionCount, 20);
  await answerMany(
    uid, second.attemptId, secondDoc.draw.questionIds, "a", 14
  );
  const passed = await finishQuiz(uid, {
    attemptId: second.attemptId,
    idempotencyKey: key(),
  });
  assert.equal(passed.ok, true);
  assert.equal(passed.data.passed, true);
  assert.equal(passed.data.correctCount, 14);
  assert.equal(passed.data.scorePercent, 70);
  assert.equal(passed.data.questionCount, 20);
  const finalizedIso = passed.data.finalizedAt;

  course1 = (await db.doc(
    `users/${uid}/courseProgress/course-01`
  ).get()).data();
  assert.equal(course1.courseId, "course-01");
  assert.equal(course1.order, 1);
  assert.equal(course1.status, "completed");
  assert.equal(course1.unlockSource, "default");
  assert.equal(course1.completedAt.toDate().toISOString(), finalizedIso);
  assert.equal(course1.finalPassedAt.toDate().toISOString(), finalizedIso);
  assert.equal(course1.finalBestScore, 14);
  assert.equal(course1.finalBestTotal, 20);
  assert.equal(course1.contentVersion, VERSION);

  const course2Snap = await db.doc(
    `users/${uid}/courseProgress/course-02`
  ).get();
  assert.equal(course2Snap.exists, true);
  const course2 = course2Snap.data();
  assert.equal(course2.courseId, "course-02");
  assert.equal(course2.order, 2);
  assert.equal(course2.status, "unlocked");
  assert.equal(course2.unlockSource, "finalPass");
  assert.equal(course2.unlockedByAttemptId, second.attemptId);
  assert.equal(course2.unlockedAt.toDate().toISOString(), finalizedIso);
  assert.equal(course2.completedAt, null);
  assert.equal(course2.finalPassedAt, null);
  assert.equal(course2.finalBestScore, null);
  assert.equal(course2.finalBestTotal, 20);
  assert.equal(course2.contentVersion, VERSION);

  finalState = await getState(uid, FINAL_QUIZ);
  assert.equal(finalState.activeAttemptId, null);
  assert.equal(finalState.cycleAttemptsUsed, 0);
  assert.equal(finalState.totalAttempts, 2);
  assert.equal(finalState.bestCorrectCount, 14);
  assert.equal(finalState.bestScorePercent, 70);
  assert.ok(finalState.passedAt !== null);
  assert.equal(
    finalState.passedAt.toDate().toISOString(),
    finalizedIso
  );
  assert.equal(
    (await db.collection(`users/${uid}/lessonProgress`).get()).size,
    0
  );

  const progress = await getStudentProgress(uid);
  assert.equal(progress.ok, true);
  assert.equal(progress.data.courses.length, 2);
  assert.deepEqual(
    progress.data.courses.map((item) => item.courseId),
    ["course-01", "course-02"]
  );
  const progressCourse1 = progress.data.courses[0];
  const progressCourse2 = progress.data.courses[1];
  assert.equal(progressCourse1.status, "completed");
  assert.equal(progressCourse1.finalBestScore, 14);
  assert.equal(progressCourse1.finalPassedAt, finalizedIso);
  assert.equal(progressCourse2.status, "unlocked");
  assert.equal(progressCourse2.unlockSource, "finalPass");
  assert.equal(progressCourse2.unlockedAt, finalizedIso);
  assert.equal(progress.data.lessons.length, 0);
  assert.equal(progress.data.quizzes.length, 1);
  assert.equal(progress.data.quizzes[0].quizId, FINAL_QUIZ);
  assert.equal(progress.data.quizzes[0].passedAt, finalizedIso);

  const unlockedStart = await startAttempt(uid, LOCKED_FINAL_QUIZ);
  assert.equal(unlockedStart.questionCount, 20);
  assert.equal(
    (await db.doc(`users/${uid}/courseProgress/course-02`).get())
      .data().status,
    "unlocked"
  );

  const third = await startAttempt(uid, FINAL_QUIZ);
  const thirdFail = await finishQuiz(uid, {
    attemptId: third.attemptId,
    idempotencyKey: key(),
  });
  assert.equal(thirdFail.ok, true);
  assert.equal(thirdFail.data.passed, false);
  const course1AfterFail = (await db.doc(
    `users/${uid}/courseProgress/course-01`
  ).get()).data();
  assert.equal(course1AfterFail.status, "completed");
  assert.equal(course1AfterFail.finalBestScore, 14);
  assert.equal(
    course1AfterFail.completedAt.toDate().toISOString(),
    finalizedIso
  );
  assert.equal(
    course1AfterFail.finalPassedAt.toDate().toISOString(),
    finalizedIso
  );
  assert.equal(
    (await db.doc(`users/${uid}/courseProgress/course-02`).get())
      .data().status,
    "unlocked"
  );
  const stateAfterFail = await getState(uid, FINAL_QUIZ);
  assert.equal(stateAfterFail.bestCorrectCount, 14);
  assert.equal(stateAfterFail.bestScorePercent, 70);
  assert.equal(
    stateAfterFail.passedAt.toDate().toISOString(),
    finalizedIso
  );
});

test("expired attempts grade acknowledged answers once", async () => {
  const uid = await newStudent("expired-finish");
  await seedLessonProgress(uid, LESSON_ID, "course-01", true);
  const started = await startAttempt(uid);
  const drawIds = (await getAttempt(uid, started.attemptId)).draw.questionIds;
  await answerMany(uid, started.attemptId, drawIds, "a", 7);
  await backdateAttempt(uid, started.attemptId);

  const finished = await finishQuiz(uid, {
    attemptId: started.attemptId,
    idempotencyKey: key(),
  });
  assert.equal(finished.ok, true);
  assert.equal(finished.data.status, "expired");
  assert.equal(finished.data.correctCount, 7);
  assert.equal(finished.data.questionCount, 10);
  assert.equal(finished.data.scorePercent, 70);
  assert.equal(finished.data.passed, true);
  assert.equal(finished.data.review.length, 10);

  const stored = await getAttempt(uid, started.attemptId);
  assert.equal(stored.status, "expired");
  assert.equal(stored.correctCount, 7);
  assert.equal(stored.passed, true);
  assert.equal(
    stored.finalizedAt.toMillis(),
    Date.parse(finished.data.finalizedAt)
  );
  const state = await getState(uid, LESSON_QUIZ);
  assert.equal(state.activeAttemptId, null);
  assert.equal(state.cycleAttemptsUsed, 0);
  assert.equal(state.totalAttempts, 1);
  assert.ok(state.passedAt !== null);
  assert.equal(
    state.passedAt.toMillis(),
    Date.parse(finished.data.finalizedAt)
  );
  const lesson = (await db.doc(
    `users/${uid}/lessonProgress/${LESSON_ID}`
  ).get()).data();
  assert.equal(lesson.lessonQuizPassed, true);
  assert.equal(lesson.isCompleted, true);
  assert.ok(lesson.completedAt !== null);

  const retry = await finishQuiz(uid, {
    attemptId: started.attemptId,
    idempotencyKey: key(),
  });
  assert.deepEqual(retry, finished);
  assert.equal(
    (await getAttempt(uid, started.attemptId)).finalizedAt.toMillis(),
    stored.finalizedAt.toMillis()
  );
  assert.deepEqual(
    await getQuizStatus(uid, {quizId: LESSON_QUIZ}),
    {ok: false, code: "STATE_CONFLICT"}
  );
  assert.deepEqual(
    await saveAnswer(uid, started.attemptId, drawIds[0], "a", 1),
    {ok: false, code: "STATE_CONFLICT"}
  );
});

test("lazy expiry through getQuizStatus and startQuiz", async () => {
  const statusUid = await newStudent("lazy-status");
  await seedLessonProgress(statusUid, LESSON_ID, "course-01", true);
  const statusAttempt = await startAttempt(statusUid);
  const statusDoc = await getAttempt(statusUid, statusAttempt.attemptId);
  const statusDraw = statusDoc.draw.questionIds;
  await answerMany(statusUid, statusAttempt.attemptId, statusDraw, "a", 2);
  await backdateAttempt(statusUid, statusAttempt.attemptId);

  const status = await getQuizStatus(statusUid, {
    quizId: LESSON_QUIZ,
    questionIndex: "1",
  });
  assert.equal(status.ok, true);
  assert.equal(status.data.status, "expired");
  assert.equal(status.data.question.questionId, statusDraw[1]);
  assert.equal(status.data.acknowledgedAnswer.selectedOptionId, "a");
  assert.equal(status.data.acknowledgedAnswer.answerRevision, 1);
  assert.equal(status.data.acknowledgedAnswer.savedAt,
    new Date(status.data.acknowledgedAnswer.savedAt).toISOString());

  const statusStored = await getAttempt(statusUid, statusAttempt.attemptId);
  assert.equal(statusStored.status, "expired");
  assert.equal(statusStored.correctCount, 2);
  assert.equal(statusStored.passed, false);
  assert.ok(statusStored.finalizedAt !== null);
  const statusState = await getState(statusUid, LESSON_QUIZ);
  assert.equal(statusState.activeAttemptId, null);
  assert.equal(statusState.activeDeadlineAt, null);
  assert.equal(statusState.cycleAttemptsUsed, 1);
  assert.equal(statusState.totalAttempts, 1);
  assert.equal(statusState.bestCorrectCount, 2);
  assert.equal(statusState.bestScorePercent, 20);
  assert.equal(statusState.cooldownUntil, null);
  const statusLesson = (await db.doc(
    `users/${statusUid}/lessonProgress/${LESSON_ID}`
  ).get()).data();
  assert.equal(statusLesson.lessonQuizPassed, false);
  assert.equal(statusLesson.isCompleted, false);
  assert.equal(statusLesson.lessonQuizBestScore, 2);

  assert.deepEqual(
    await getQuizStatus(statusUid, {quizId: LESSON_QUIZ}),
    {ok: false, code: "STATE_CONFLICT"}
  );
  const statusFinish = await finishQuiz(statusUid, {
    attemptId: statusAttempt.attemptId,
    idempotencyKey: key(),
  });
  assert.equal(statusFinish.ok, true);
  assert.equal(statusFinish.data.status, "expired");
  assert.equal(statusFinish.data.correctCount, 2);
  assert.equal(statusFinish.data.passed, false);

  const startUid = await newStudent("lazy-start");
  await seedLessonProgress(startUid, LESSON_ID, "course-01", true);
  const firstAttempt = await startAttempt(startUid);
  await backdateAttempt(startUid, firstAttempt.attemptId);
  const replacement = await startAttempt(startUid);
  assert.notEqual(replacement.attemptId, firstAttempt.attemptId);
  const firstStored = await getAttempt(startUid, firstAttempt.attemptId);
  assert.equal(firstStored.status, "expired");
  assert.equal(firstStored.correctCount, 0);
  assert.equal(firstStored.passed, false);
  assert.ok(firstStored.finalizedAt !== null);
  const replacementState = await getState(startUid, LESSON_QUIZ);
  assert.equal(replacementState.activeAttemptId, replacement.attemptId);
  assert.equal(replacementState.cycleAttemptsUsed, 2);
  assert.equal(replacementState.totalAttempts, 2);
  assert.equal(replacementState.bestCorrectCount, 0);
  assert.equal(
    (await db.collection(`users/${startUid}/attempts`).get()).size,
    2
  );
  const oldFinish = await finishQuiz(startUid, {
    attemptId: firstAttempt.attemptId,
    idempotencyKey: key(),
  });
  assert.equal(oldFinish.ok, true);
  assert.equal(oldFinish.data.status, "expired");
  assert.equal(oldFinish.data.correctCount, 0);
  const activeStatus = await getQuizStatus(startUid, {quizId: LESSON_QUIZ});
  assert.equal(activeStatus.ok, true);
  assert.equal(activeStatus.data.attemptId, replacement.attemptId);
  assert.equal(activeStatus.data.status, "active");
});

test("concurrent starts, revisions, finishes, and save/finish race", async () => {
  const startUid = await newStudent("parallel-start");
  await seedLessonProgress(startUid, LESSON_ID, "course-01", true);
  const key1 = key();
  const key2 = key();
  const [start1, start2] = await Promise.all([
    startQuiz(startUid, {quizId: LESSON_QUIZ, idempotencyKey: key1}),
    startQuiz(startUid, {quizId: LESSON_QUIZ, idempotencyKey: key2}),
  ]);
  assert.equal(start1.ok, true, JSON.stringify(start1));
  assert.equal(start2.ok, true, JSON.stringify(start2));
  assert.equal(start1.data.attemptId, start2.data.attemptId);
  assert.equal(
    start1.data.question.questionId,
    start2.data.question.questionId
  );
  assert.equal(
    (await db.collection(`users/${startUid}/attempts`).get()).size,
    1
  );
  const startState = await getState(startUid, LESSON_QUIZ);
  assert.equal(startState.totalAttempts, 1);
  assert.equal(startState.cycleAttemptsUsed, 1);
  assert.equal(
    (await db.doc(`users/${startUid}/idempotency/` +
      idempotencyId(startUid, "startQuiz", key1)).get()).exists,
    true
  );
  assert.equal(
    (await db.doc(`users/${startUid}/idempotency/` +
      idempotencyId(startUid, "startQuiz", key2)).get()).exists,
    true
  );

  const saveUid = await newStudent("parallel-save");
  await seedLessonProgress(saveUid, LESSON_ID, "course-01", true);
  const saveAttempt = await startAttempt(saveUid);
  const saveDraw = (await getAttempt(saveUid, saveAttempt.attemptId))
    .draw.questionIds;
  const saveQid = saveDraw[0];
  const [saveA, saveB] = await Promise.all([
    saveAnswer(saveUid, saveAttempt.attemptId, saveQid, "a", 0),
    saveAnswer(saveUid, saveAttempt.attemptId, saveQid, "b", 0),
  ]);
  const winners = [saveA, saveB].filter((result) => result.ok);
  const losers = [saveA, saveB].filter((result) => !result.ok);
  assert.equal(winners.length, 1, JSON.stringify([saveA, saveB]));
  assert.equal(losers.length, 1);
  assert.equal(winners[0].data.answerRevision, 1);
  assert.equal(losers[0].code, "ANSWER_REVISION_CONFLICT");
  assert.equal(losers[0].details.currentRevision, 1);
  assert.equal(
    losers[0].details.currentAnswer.selectedOptionId,
    winners[0].data.selectedOptionId
  );
  const storedSave = await getAttempt(saveUid, saveAttempt.attemptId);
  assert.equal(storedSave.saveCount, 1);
  assert.equal(storedSave.answers[saveQid].answerRevision, 1);
  assert.equal(
    storedSave.answers[saveQid].selectedOptionId,
    winners[0].data.selectedOptionId
  );

  const finishUid = await newStudent("parallel-finish");
  await seedLessonProgress(finishUid, LESSON_ID, "course-01", true);
  const finishAttempt = await startAttempt(finishUid);
  const finishDraw = (await getAttempt(finishUid, finishAttempt.attemptId))
    .draw.questionIds;
  await answerMany(finishUid, finishAttempt.attemptId, finishDraw, "a", 7);
  const [finish1, finish2] = await Promise.all([
    finishQuiz(finishUid, {
      attemptId: finishAttempt.attemptId,
      idempotencyKey: key(),
    }),
    finishQuiz(finishUid, {
      attemptId: finishAttempt.attemptId,
      idempotencyKey: key(),
    }),
  ]);
  assert.equal(finish1.ok, true, JSON.stringify(finish1));
  assert.equal(finish2.ok, true, JSON.stringify(finish2));
  assert.deepEqual(finish1.data, finish2.data);
  assert.equal(finish1.data.correctCount, 7);
  assert.equal(finish1.data.passed, true);
  const finishState = await getState(finishUid, LESSON_QUIZ);
  assert.equal(finishState.totalAttempts, 1);
  assert.equal(finishState.cycleAttemptsUsed, 0);
  assert.equal(
    (await db.collection(`users/${finishUid}/attempts`).get()).size,
    1
  );

  for (let index = 0; index < 2; index += 1) {
    const raceUid = await newStudent(`race-${index}`);
    await seedLessonProgress(raceUid, LESSON_ID, "course-01", true);
    const raceAttempt = await startAttempt(raceUid);
    const raceDraw = (await getAttempt(raceUid, raceAttempt.attemptId))
      .draw.questionIds;
    const [finishResult, saveResult] = await Promise.all([
      finishQuiz(raceUid, {
        attemptId: raceAttempt.attemptId,
        idempotencyKey: key(),
      }),
      saveAnswer(raceUid, raceAttempt.attemptId, raceDraw[0], "a", 0),
    ]);
    assert.equal(finishResult.ok, true, JSON.stringify(finishResult));
    assert.equal(finishResult.data.status, "finalized");
    const stored = await getAttempt(raceUid, raceAttempt.attemptId);
    assert.equal(stored.status, "finalized");
    if (saveResult.ok) {
      assert.equal(finishResult.data.correctCount, 1);
      assert.equal(stored.answers[raceDraw[0]].selectedOptionId, "a");
      assert.equal(stored.answers[raceDraw[0]].answerRevision, 1);
      assert.equal(
        finishResult.data.review[0].selectedOptionId,
        "a"
      );
      assert.equal(finishResult.data.review[0].isCorrect, true);
    } else {
      assert.equal(saveResult.code, "STATE_CONFLICT");
      assert.equal(finishResult.data.correctCount, 0);
      assert.equal(stored.answers?.[raceDraw[0]], undefined);
      assert.equal(
        finishResult.data.review[0].selectedOptionId,
        null
      );
    }
    const raceState = await getState(raceUid, LESSON_QUIZ);
    assert.equal(raceState.totalAttempts, 1);
  }
});

test("deletion races fail closed and never resurrect progress", async () => {
  for (let index = 0; index < 2; index += 1) {
    const saveUid = await newStudent(`delete-save-${index}`);
    await seedLessonProgress(saveUid, LESSON_ID, "course-01", true);
    const saveAttempt = await startAttempt(saveUid);
    const saveDraw = (await getAttempt(saveUid, saveAttempt.attemptId))
      .draw.questionIds;
    const [deleted, saveResult] = await Promise.all([
      deleteAccountForUser(saveUid),
      saveAnswer(saveUid, saveAttempt.attemptId, saveDraw[0], "a", 0),
    ]);
    assert.deepEqual(deleted, {
      ok: true,
      uid: saveUid,
      status: "purged",
    });
    if (saveResult.ok) {
      assert.equal(saveResult.data.answerRevision, 1);
    } else {
      assert.deepEqual(saveResult, {ok: false, code: "FORBIDDEN"});
    }
    const tombstone = (await db.doc(
      `accountTombstones/${saveUid}`
    ).get()).data();
    assert.equal(tombstone.status, "purged");
    assert.equal(
      (await db.doc(`users/${saveUid}`).get()).exists,
      false
    );
    for (const name of [
      "courseProgress", "lessonProgress", "attempts", "quizState",
      "idempotency",
    ]) {
      const remaining = await db.collection(
        `users/${saveUid}/${name}`
      ).get();
      assert.equal(remaining.size, 0, `${name} was not purged`);
    }
    assert.deepEqual(await getStudentProgress(saveUid), {
      ok: false,
      code: "FORBIDDEN",
    });
    assert.deepEqual(
      await submitCheckpointAnswer(saveUid, {
        checkpointId: "cp-01",
        lessonId: LESSON_ID,
        selectedOptionId: "a",
        idempotencyKey: key(),
      }),
      {ok: false, code: "FORBIDDEN"}
    );
    assert.deepEqual(
      await startQuiz(saveUid, {
        quizId: LESSON_QUIZ,
        idempotencyKey: key(),
      }),
      {ok: false, code: "FORBIDDEN"}
    );
  }

  for (let index = 0; index < 2; index += 1) {
    const finishUid = await newStudent(`delete-finish-${index}`);
    await seedLessonProgress(finishUid, LESSON_ID, "course-01", true);
    const finishAttempt = await startAttempt(finishUid);
    const [deleted, finishResult] = await Promise.all([
      deleteAccountForUser(finishUid),
      finishQuiz(finishUid, {
        attemptId: finishAttempt.attemptId,
        idempotencyKey: key(),
      }),
    ]);
    assert.deepEqual(deleted, {
      ok: true,
      uid: finishUid,
      status: "purged",
    });
    if (finishResult.ok) {
      assert.equal(finishResult.data.status, "finalized");
    } else {
      assert.deepEqual(finishResult, {ok: false, code: "FORBIDDEN"});
    }
    assert.equal(
      (await db.doc(`accountTombstones/${finishUid}`).get()).data().status,
      "purged"
    );
    assert.equal(
      (await db.doc(`users/${finishUid}`).get()).exists,
      false
    );
    for (const name of [
      "courseProgress", "lessonProgress", "attempts", "quizState",
      "idempotency",
    ]) {
      const remaining = await db.collection(
        `users/${finishUid}/${name}`
      ).get();
      assert.equal(remaining.size, 0, `${name} was not purged`);
    }
    assert.deepEqual(
      await getQuizStatus(finishUid, {quizId: LESSON_QUIZ}),
      {ok: false, code: "FORBIDDEN"}
    );
  }
});

test("cooldown on one quiz does not block another quiz", async () => {
  const uid = await newStudent("quiz-isolation");
  await seedLessonProgress(uid, LESSON_ID, "course-01", true);

  const cooldownUntil = Timestamp.fromMillis(Date.now() + 30 * 60 * 1000);
  await db.doc(`users/${uid}/quizState/${LESSON_QUIZ}`).set({
    quizId: LESSON_QUIZ,
    courseId: "course-01",
    lessonId: LESSON_ID,
    type: "lesson",
    activeAttemptId: null,
    activeDeadlineAt: null,
    lastAttemptAt: null,
    cycleAttemptsUsed: 0,
    cycleNumber: 1,
    cooldownUntil,
    cooldownReason: "threeFailures",
    bestCorrectCount: null,
    bestScorePercent: null,
    totalAttempts: 0,
    passedAt: null,
    updatedAt: Timestamp.now(),
  });

  const blocked = await startQuiz(uid, {
    quizId: LESSON_QUIZ,
    idempotencyKey: key(),
  });
  assert.deepEqual(blocked, {
    ok: false,
    code: "COOLDOWN_ACTIVE",
    details: {cooldownUntil: cooldownUntil.toDate().toISOString()},
  });

  const stateAfterBlock = await getState(uid, LESSON_QUIZ);
  assert.equal(stateAfterBlock.cooldownUntil.toMillis(), cooldownUntil.toMillis());
  assert.equal(stateAfterBlock.cooldownReason, "threeFailures");

  const startedFinal = await startAttempt(uid, FINAL_QUIZ);
  assert.equal(startedFinal.questionCount, 20);
});

test("checkpoint retries do not consume formal attempts", async () => {
  const uid = await newStudent("checkpoint-retry");
  await seedLessonProgress(uid, LESSON_ID, "course-01", true);
  const attempt = await startAttempt(uid);
  const stateBefore = await getState(uid, LESSON_QUIZ);
  assert.equal(stateBefore.cycleAttemptsUsed, 1);
  await passCheckpoint(uid);
  await passCheckpoint(uid);
  const stateAfter = await getState(uid, LESSON_QUIZ);
  assert.equal(stateAfter.cycleAttemptsUsed, 1);
  const attemptsSnap = await db.collection(`users/${uid}/attempts`).get();
  assert.equal(attemptsSnap.size, 1);
});

test("getStudentProgress is read-only and creates no idempotency record", async () => {
  const uid = await newStudent("progress-readonly");
  await seedLessonProgress(uid, LESSON_ID, "course-01", true);
  const idemCountBefore = (await db.collection(`users/${uid}/idempotency`).get()).size;
  const progress = await getStudentProgress(uid);
  assert.equal(progress.ok, true);
  assert.deepEqual(Object.keys(progress.data), [
    "courses", "lessons", "quizzes",
  ]);
  const idemCountAfter = (await db.collection(`users/${uid}/idempotency`).get()).size;
  assert.equal(idemCountAfter, idemCountBefore);
});

test("exact deadline boundary: save rejected and attempt expires once", async () => {
  const uid = await newStudent("boundary");
  await seedLessonProgress(uid, LESSON_ID, "course-01", true);
  const started = await startAttempt(uid);
  const attempt = await getAttempt(uid, started.attemptId);
  const drawIds = attempt.draw.questionIds;
  const first = await saveAnswer(uid, started.attemptId, drawIds[0], "a", 0);
  assert.equal(first.ok, true);
  await setAttemptDeadline(uid, started.attemptId, LESSON_QUIZ, Timestamp.now());
  assert.deepEqual(
    await saveAnswer(uid, started.attemptId, drawIds[1], "b", 0),
    {ok: false, code: "STATE_CONFLICT"}
  );
  const status = await getQuizStatus(uid, {
    quizId: LESSON_QUIZ,
    questionIndex: "0",
  });
  assert.equal(status.ok, true);
  assert.equal(status.data.status, "expired");
  const stored = await getAttempt(uid, started.attemptId);
  assert.equal(stored.status, "expired");
  assert.equal(stored.correctCount, 1);
  assert.ok(stored.finalizedAt !== null);
  const finishKey = key();
  const finished = await finishQuiz(uid, {
    attemptId: started.attemptId,
    idempotencyKey: finishKey,
  });
  assert.equal(finished.ok, true);
  assert.equal(finished.data.status, "expired");
  assert.equal(finished.data.correctCount, 1);
  const storedAfterFinish = await getAttempt(uid, started.attemptId);
  assert.equal(storedAfterFinish.correctCount, 1);
  assert.equal(
    storedAfterFinish.finalizedAt.toMillis(),
    stored.finalizedAt.toMillis()
  );
  const replayFinish = await finishQuiz(uid, {
    attemptId: started.attemptId,
    idempotencyKey: key(),
  });
  assert.equal(replayFinish.ok, true);
  assert.equal(replayFinish.data.status, "expired");
  assert.equal(replayFinish.data.correctCount, 1);
});

test("cross-account attempt isolation", async () => {
  const uidA = await newStudent("cross-a");
  await seedLessonProgress(uidA, LESSON_ID, "course-01", true);
  const startedA = await startAttempt(uidA);
  const attemptA = await getAttempt(uidA, startedA.attemptId);
  const qid = attemptA.draw.questionIds[0];
  const uidB = await newStudent("cross-b");
  await seedLessonProgress(uidB, LESSON_ID, "course-01", true);
  assert.deepEqual(
    await saveAnswer(uidB, startedA.attemptId, qid, "a", 0),
    {ok: false, code: "NOT_FOUND"}
  );
  assert.deepEqual(
    await finishQuiz(uidB, {
      attemptId: startedA.attemptId,
      idempotencyKey: key(),
    }),
    {ok: false, code: "NOT_FOUND"}
  );
  assert.deepEqual(
    await getQuizStatus(uidB, {quizId: LESSON_QUIZ}),
    {ok: false, code: "STATE_CONFLICT"}
  );
  const [resumeA, startB] = await Promise.all([
    startAttempt(uidA),
    startAttempt(uidB),
  ]);
  assert.equal(resumeA.attemptId, startedA.attemptId);
  assert.notEqual(startB.attemptId, startedA.attemptId);
  const statusB = await getQuizStatus(uidB, {quizId: LESSON_QUIZ});
  assert.equal(statusB.ok, true);
  assert.equal(statusB.data.attemptId, startB.attemptId);
  const attemptsA = (await db.collection(`users/${uidA}/attempts`).get()).size;
  const attemptsB = (await db.collection(`users/${uidB}/attempts`).get()).size;
  assert.equal(attemptsA, 1);
  assert.equal(attemptsB, 1);
});

test("overlapping start, save, and finish", async () => {
  const uid = await newStudent("overlap");
  await seedLessonProgress(uid, LESSON_ID, "course-01", true);
  const [s1, s2] = await Promise.all([
    startQuiz(uid, {quizId: LESSON_QUIZ, idempotencyKey: key()}),
    startQuiz(uid, {quizId: LESSON_QUIZ, idempotencyKey: key()}),
  ]);
  assert.equal(s1.ok, true, JSON.stringify(s1));
  assert.equal(s2.ok, true, JSON.stringify(s2));
  assert.equal(s1.data.attemptId, s2.data.attemptId);
  const attemptId = s1.data.attemptId;
  const attempt = await getAttempt(uid, attemptId);
  const drawIds = attempt.draw.questionIds;
  const save1 = saveAnswer(uid, attemptId, drawIds[0], "a", 0, key());
  const save2 = saveAnswer(uid, attemptId, drawIds[1], "b", 0, key());
  const finish = finishQuiz(uid, {
    attemptId,
    idempotencyKey: key(),
  });
  const [r1, r2, f] = await Promise.all([save1, save2, finish]);
  for (const result of [r1, r2]) {
    assert.ok(
      result.ok === true ||
        (result.ok === false && result.code === "STATE_CONFLICT"),
      JSON.stringify(result)
    );
  }
  assert.equal(f.ok, true, JSON.stringify(f));
  assert.equal(f.data.status, "finalized");
  const stored = await getAttempt(uid, attemptId);
  assert.equal(stored.status, "finalized");
  assert.equal(stored.correctCount, f.data.correctCount);
  assert.ok(stored.finalizedAt !== null);
  assert.equal(
    (await db.collection(`users/${uid}/attempts`).get()).size,
    1
  );
  const replayFinish = await finishQuiz(uid, {
    attemptId,
    idempotencyKey: key(),
  });
  assert.equal(replayFinish.ok, true);
  assert.equal(replayFinish.data.status, "finalized");
  assert.equal(replayFinish.data.correctCount, f.data.correctCount);
});

test("network disconnect simulation: deadline not extended; lazy expiry from acknowledged answers only", async () => {
  const uid = await newStudent("disconnect");
  await seedLessonProgress(uid, LESSON_ID, "course-01", true);
  const started = await startAttempt(uid);
  const attempt = await getAttempt(uid, started.attemptId);
  const drawIds = attempt.draw.questionIds;
  await answerMany(uid, started.attemptId, drawIds.slice(0, 1), "a", 1);
  await backdateAttempt(uid, started.attemptId);
  const storedBeforeStatus = await getAttempt(uid, started.attemptId);
  const deadlineAfterBackdate = storedBeforeStatus.deadlineAt;
  const status = await getQuizStatus(uid, {
    quizId: LESSON_QUIZ,
    questionIndex: "0",
  });
  assert.equal(status.ok, true);
  assert.equal(status.data.status, "expired");
  const stored = await getAttempt(uid, started.attemptId);
  assert.equal(stored.status, "expired");
  assert.equal(stored.correctCount, 1);
  assert.ok(stored.finalizedAt !== null);
  assert.equal(stored.deadlineAt.toMillis(), deadlineAfterBackdate.toMillis());
  const finished = await finishQuiz(uid, {
    attemptId: started.attemptId,
    idempotencyKey: key(),
  });
  assert.equal(finished.ok, true);
  assert.equal(finished.data.status, "expired");
  assert.equal(finished.data.correctCount, 1);
  const storedAfterFinish = await getAttempt(uid, started.attemptId);
  assert.equal(storedAfterFinish.correctCount, 1);
  assert.equal(
    storedAfterFinish.finalizedAt.toMillis(),
    stored.finalizedAt.toMillis()
  );
});
