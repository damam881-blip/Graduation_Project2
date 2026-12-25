import {createHash, randomInt} from "node:crypto";
import {Timestamp, getFirestore} from "firebase-admin/firestore";
import type {
  DocumentData,
  DocumentReference,
  DocumentSnapshot,
  Firestore,
  Transaction,
} from "firebase-admin/firestore";
import type {ApiErrorCode} from "./api-errors";

export type LocalizedText = {en: string; ar: string};

export type DeliveredOption = {
  optionId: string;
  text: LocalizedText;
};

export type DeliveredQuestion = {
  questionIndex: number;
  questionId: string;
  type: "mcq" | "true_false";
  prompt: LocalizedText;
  options: DeliveredOption[];
};

export type AcknowledgedAnswer = {
  selectedOptionId: string;
  answerRevision: number;
  savedAt: string;
};

export type ApiErrorDetails = {
  cooldownUntil?: string | null;
  currentAnswer?: AcknowledgedAnswer | null;
  currentRevision?: number;
};

export type CheckpointAnswerView = {
  correct: boolean;
  checkpointPassed: boolean;
  contentVersion: string;
  explanation: LocalizedText | null;
};

export type StartQuizView = {
  attemptId: string;
  quizId: string;
  questionCount: number;
  startedAt: string;
  deadlineAt: string;
  status: "active";
  question: DeliveredQuestion;
};

export type QuizStatusView = {
  attemptId: string;
  quizId: string;
  status: "active" | "expired" | "finalized";
  deadlineAt: string;
  question: DeliveredQuestion;
  acknowledgedAnswer: AcknowledgedAnswer | null;
};

export type SaveQuizAnswerView = {
  attemptId: string;
  questionId: string;
  selectedOptionId: string;
  answerRevision: number;
  savedAt: string;
};

export type ReviewItem = {
  questionId: string;
  selectedOptionId: string | null;
  correctOptionId: string;
  isCorrect: boolean;
  explanation: LocalizedText;
};

export type FinishQuizView = {
  attemptId: string;
  quizId: string;
  status: "finalized" | "expired";
  correctCount: number;
  questionCount: number;
  scorePercent: number;
  passed: boolean;
  finalizedAt: string;
  review: ReviewItem[];
};

export type CourseProgressView = {
  courseId: string;
  order: number;
  status: "locked" | "unlocked" | "inProgress" | "completed";
  unlockedAt: string | null;
  unlockSource: "default" | "finalPass" | "admin" | null;
  completedAt: string | null;
  finalPassedAt: string | null;
  finalBestScore: number | null;
  finalBestTotal: number;
  contentVersion: string;
  updatedAt: string;
};

export type LessonProgressView = {
  lessonId: string;
  courseId: string;
  lessonOrder: number;
  checkpointPassed: boolean;
  checkpointPassedAt: string | null;
  checkpointContentVersion: string | null;
  isCompleted: boolean;
  completedAt: string | null;
  lessonQuizPassed: boolean;
  lessonQuizBestScore: number | null;
  lastAttemptId: string | null;
  contentVersion: string;
  updatedAt: string;
};

export type QuizProgressView = {
  quizId: string;
  cycleNumber: number;
  cycleAttemptsUsed: number;
  cooldownUntil: string | null;
  bestCorrectCount: number | null;
  bestScorePercent: number | null;
  totalAttempts: number;
  passedAt: string | null;
  updatedAt: string;
};

export type StudentProgressView = {
  courses: CourseProgressView[];
  lessons: LessonProgressView[];
  quizzes: QuizProgressView[];
};

export type AssessmentResult<T> =
  | {ok: true; data: T}
  | {ok: false; code: ApiErrorCode; details?: ApiErrorDetails};

/**
 * Internal error carrying an API error code and optional conflict details.
 */
class AssessmentError extends Error {
  readonly code: ApiErrorCode;
  readonly details?: ApiErrorDetails;

  /**
   * Creates an assessment error.
   *
   * @param {ApiErrorCode} code - Stable API error code.
   * @param {ApiErrorDetails} [details] - Optional conflict details.
   */
  constructor(code: ApiErrorCode, details?: ApiErrorDetails) {
    super(code);
    this.name = "AssessmentError";
    this.code = code;
    this.details = details;
  }
}

const IDEMPOTENCY_TTL_MS = 24 * 60 * 60 * 1000;
const COOLDOWN_MS = 30 * 60 * 1000;
const MAX_ATTEMPTS_DEFAULT = 3;
const ULID_CHARS = "0123456789ABCDEFGHJKMNPQRSTVWXYZ";
const UUID_PATTERN =
  /^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i;

/**
 * Checks whether a value is a plain JSON object.
 *
 * @param {unknown} value - Candidate value.
 * @return {boolean} True for non-null, non-array objects.
 */
function isPlainObject(value: unknown): value is Record<string, unknown> {
  return typeof value === "object" && value !== null && !Array.isArray(value);
}

/**
 * Checks a non-empty identifier string.
 *
 * @param {unknown} value - Candidate value.
 * @return {boolean} True when non-empty and bounded.
 */
function isIdString(value: unknown): value is string {
  return typeof value === "string" &&
    value.length > 0 &&
    value.length <= 256 &&
    value.trim().length > 0;
}

/**
 * Checks a UUID v4 idempotency key.
 *
 * @param {unknown} value - Candidate value.
 * @return {boolean} True when it matches the UUID v4 grammar.
 */
function isUuid(value: unknown): value is string {
  return typeof value === "string" && UUID_PATTERN.test(value);
}

/**
 * Checks an object has exactly the allowed keys and all required keys.
 *
 * @param {Record<string, unknown>} value - Candidate object.
 * @param {string[]} required - Required key names.
 * @param {string[]} allowed - Allowed key names.
 * @return {boolean} True when keys match the schema.
 */
function hasExactKeys(
  value: Record<string, unknown>,
  required: string[],
  allowed: string[]
): boolean {
  const keys = Object.keys(value);
  if (keys.some((key) => !allowed.includes(key))) {
    return false;
  }
  return required.every((key) => key in value);
}

/**
 * Converts a Firestore timestamp-like value to epoch milliseconds.
 *
 * @param {unknown} value - Candidate timestamp.
 * @return {number | null} Epoch milliseconds or null.
 */
function toMillis(value: unknown): number | null {
  if (value instanceof Timestamp) {
    return value.toMillis();
  }
  if (value instanceof Date) {
    return value.getTime();
  }
  if (typeof value === "number" && Number.isFinite(value)) {
    return value;
  }
  if (isPlainObject(value)) {
    if (typeof value.toMillis === "function") {
      const result = (value as {toMillis: () => number}).toMillis();
      return Number.isFinite(result) ? result : null;
    }
    const seconds = value._seconds ?? value.seconds;
    const nanos = value._nanoseconds ?? value.nanoseconds;
    if (typeof seconds === "number") {
      const extra = typeof nanos === "number" ? nanos : 0;
      return seconds * 1000 + Math.floor(extra / 1e6);
    }
  }
  return null;
}

/**
 * Converts a Firestore timestamp-like value to ISO-8601 UTC.
 *
 * @param {unknown} value - Candidate timestamp.
 * @return {string | null} ISO string or null.
 */
function toIso(value: unknown): string | null {
  if (typeof value === "string") {
    const millis = Date.parse(value);
    return Number.isNaN(millis) ? null : new Date(millis).toISOString();
  }
  const millis = toMillis(value);
  return millis === null ? null : new Date(millis).toISOString();
}

/**
 * Converts a required timestamp, falling back to the epoch only for
 * malformed legacy documents.
 *
 * @param {unknown} value - Candidate timestamp.
 * @return {string} ISO-8601 UTC string.
 */
function toIsoRequired(value: unknown): string {
  return toIso(value) ?? new Date(0).toISOString();
}

/**
 * Normalizes a localized map to exactly `{en, ar}`.
 *
 * @param {unknown} value - Candidate localized object.
 * @return {LocalizedText} Normalized text.
 */
function localized(value: unknown): LocalizedText {
  const data = isPlainObject(value) ? value : {};
  return {
    en: typeof data.en === "string" ? data.en : "",
    ar: typeof data.ar === "string" ? data.ar : "",
  };
}

/**
 * Canonicalizes JSON-compatible values by sorting object keys.
 *
 * @param {unknown} value - Value to canonicalize.
 * @return {unknown} Canonical value.
 */
function canonicalize(value: unknown): unknown {
  if (Array.isArray(value)) {
    return value.map((item) => canonicalize(item));
  }
  if (isPlainObject(value)) {
    const sorted: Record<string, unknown> = {};
    for (const key of Object.keys(value).sort()) {
      sorted[key] = canonicalize(value[key]);
    }
    return sorted;
  }
  return value;
}

/**
 * Serializes a value with deterministic key ordering.
 *
 * @param {unknown} value - Value to serialize.
 * @return {string} Canonical JSON.
 */
function canonicalJson(value: unknown): string {
  return JSON.stringify(canonicalize(value));
}

/**
 * Hashes text with SHA-256 hex.
 *
 * @param {string} text - Text to digest.
 * @return {string} Hex digest.
 */
function sha256(text: string): string {
  return createHash("sha256").update(text).digest("hex");
}

/**
 * Hashes the canonical request body for idempotency comparison.
 *
 * @param {unknown} request - Validated request payload.
 * @return {string} Hex SHA-256 digest.
 */
function requestHash(request: unknown): string {
  return sha256(canonicalJson(request));
}

/**
 * Computes the idempotency document ID.
 *
 * @param {string} uid - Owner UID.
 * @param {string} operation - Mutation operation name.
 * @param {string} clientKey - Client idempotency key.
 * @return {string} Hex SHA-256 document ID.
 */
function idempotencyDocId(
  uid: string,
  operation: string,
  clientKey: string
): string {
  return sha256(`${uid}|${operation}|${clientKey}`);
}

/**
 * Returns the idempotency document reference for a mutation.
 *
 * @param {Firestore} db - Firestore instance.
 * @param {string} uid - Owner UID.
 * @param {string} operation - Mutation operation name.
 * @param {string} clientKey - Client idempotency key.
 * @return {DocumentReference} Idempotency document reference.
 */
function idempotencyRef(
  db: Firestore,
  uid: string,
  operation: string,
  clientKey: string
): DocumentReference {
  return db.collection("users").doc(uid).collection("idempotency")
    .doc(idempotencyDocId(uid, operation, clientKey));
}

/**
 * Reads and validates the caller tombstone and profile inside a transaction.
 *
 * @param {Transaction} tx - Active transaction.
 * @param {Firestore} db - Firestore instance.
 * @param {string} uid - Verified caller UID.
 * @return {Promise<void>} Resolves when eligible; throws FORBIDDEN.
 */
async function requireActiveStudent(
  tx: Transaction,
  db: Firestore,
  uid: string
): Promise<void> {
  const tombstone = await tx.get(db.collection("accountTombstones").doc(uid));
  if (tombstone.exists) {
    throw new AssessmentError("FORBIDDEN");
  }
  const profile = await tx.get(db.collection("users").doc(uid));
  if (!profile.exists) {
    throw new AssessmentError("FORBIDDEN");
  }
  const data = profile.data() ?? {};
  if (data.status !== "active" || data.role !== "student") {
    throw new AssessmentError("FORBIDDEN");
  }
}

/**
 * Checks an idempotency record inside a transaction.
 *
 * @param {Transaction} tx - Active transaction.
 * @param {Firestore} db - Firestore instance.
 * @param {string} uid - Owner UID.
 * @param {string} operation - Mutation name.
 * @param {string} clientKey - Client key.
 * @param {string} hash - Canonical request hash.
 * @param {number} nowMs - Current server time.
 * @return {Promise<object>} Reference and optional replay payload.
 */
async function checkIdempotency(
  tx: Transaction,
  db: Firestore,
  uid: string,
  operation: string,
  clientKey: string,
  hash: string,
  nowMs: number
): Promise<{
  ref: DocumentReference;
  replay: unknown;
}> {
  const ref = idempotencyRef(db, uid, operation, clientKey);
  const snapshot = await tx.get(ref);
  if (!snapshot.exists) {
    return {ref, replay: undefined};
  }
  const data = snapshot.data() ?? {};
  const expiresMs = toMillis(data.expiresAt);
  if (expiresMs !== null && expiresMs <= nowMs) {
    return {ref, replay: undefined};
  }
  if (data.operation !== operation || data.requestHash !== hash) {
    throw new AssessmentError("IDEMPOTENCY_KEY_CONFLICT");
  }
  if (!("response" in data)) {
    return {ref, replay: undefined};
  }
  return {ref, replay: data.response};
}

/**
 * Writes a mutation replay record inside a transaction.
 *
 * @param {Transaction} tx - Active transaction.
 * @param {DocumentReference} ref - Idempotency document reference.
 * @param {string} operation - Mutation name.
 * @param {string} hash - Canonical request hash.
 * @param {unknown} response - Response data to replay.
 * @param {number} nowMs - Current server time.
 * @return {void} Nothing.
 */
function writeIdempotency(
  tx: Transaction,
  ref: DocumentReference,
  operation: string,
  hash: string,
  response: unknown,
  nowMs: number
): void {
  const createdAt = Timestamp.fromMillis(nowMs);
  tx.set(ref, {
    operation,
    requestHash: hash,
    response,
    createdAt,
    expiresAt: Timestamp.fromMillis(nowMs + IDEMPOTENCY_TTL_MS),
  });
}

/**
 * Reads the active published content version inside a transaction.
 *
 * @param {Transaction} tx - Active transaction.
 * @param {Firestore} db - Firestore instance.
 * @return {Promise<string>} Published version ID.
 */
async function readActiveVersion(
  tx: Transaction,
  db: Firestore
): Promise<string> {
  const snapshot = await tx.get(db.doc("system/publishedContentVersion"));
  const version = snapshot.exists ? snapshot.data()?.contentVersion : null;
  if (typeof version !== "string" || version.length === 0) {
    throw new AssessmentError("SERVICE_UNAVAILABLE");
  }
  return version;
}

/**
 * Reads a public quiz definition inside a transaction.
 *
 * @param {Transaction} tx - Active transaction.
 * @param {Firestore} db - Firestore instance.
 * @param {string} version - Pinned content version.
 * @param {string} quizId - Quiz ID.
 * @return {Promise<DocumentData>} Quiz definition.
 */
async function readQuizDefinition(
  tx: Transaction,
  db: Firestore,
  version: string,
  quizId: string
): Promise<DocumentData> {
  const ref = db.doc(`contentVersions/${version}/quizzes/${quizId}`);
  const snapshot = await tx.get(ref);
  if (!snapshot.exists) {
    throw new AssessmentError("NOT_FOUND");
  }
  const data = snapshot.data() ?? {};
  if (data.type !== "lesson" && data.type !== "final") {
    throw new AssessmentError("SERVICE_UNAVAILABLE");
  }
  return data;
}

/**
 * Derives the course ID from a canonical lesson ID.
 *
 * @param {string} lessonId - Lesson ID such as lesson-01-01.
 * @return {string} Course ID.
 */
function courseIdFromLessonId(lessonId: string): string {
  const match = /^lesson-(\d{2})-\d{2}$/.exec(lessonId);
  if (!match) {
    throw new AssessmentError("NOT_FOUND");
  }
  return `course-${match[1]}`;
}

/**
 * Parses the numeric course suffix.
 *
 * @param {string} courseId - Course ID such as course-01.
 * @return {number} One-based course number, or 0 when malformed.
 */
function courseNumber(courseId: string): number {
  const match = /^course-(\d{2})$/.exec(courseId);
  if (!match) {
    return 0;
  }
  const value = Number.parseInt(match[1], 10);
  return Number.isInteger(value) && value > 0 ? value : 0;
}

/**
 * Returns the next course ID, if any.
 *
 * @param {string} courseId - Current course ID.
 * @return {string | null} Next course ID or null after course-06.
 */
function nextCourseId(courseId: string): string | null {
  const current = courseNumber(courseId);
  if (current < 1 || current >= 6) {
    return null;
  }
  return `course-${String(current + 1).padStart(2, "0")}`;
}

/**
 * Parses the lesson order suffix as a fallback.
 *
 * @param {string} lessonId - Lesson ID.
 * @return {number} One-based lesson order.
 */
function lessonOrderFromId(lessonId: string): number {
  const match = /-(\d{2})$/.exec(lessonId);
  const value = match ? Number.parseInt(match[1], 10) : 0;
  return Number.isInteger(value) && value > 0 ? value : 1;
}

/**
 * Checks whether a stored course-progress status grants access.
 *
 * @param {DocumentData | null} progress - Stored course progress.
 * @return {boolean} True when the course is unlocked or completed.
 */
function courseAccessible(progress: DocumentData | null): boolean {
  if (!progress) {
    return false;
  }
  return progress.status === "unlocked" ||
    progress.status === "inProgress" ||
    progress.status === "completed";
}

/**
 * Creates a default quiz-state document.
 *
 * @param {string} quizId - Quiz ID.
 * @param {DocumentData} quiz - Quiz definition.
 * @return {DocumentData} Default state.
 */
function defaultQuizState(quizId: string, quiz: DocumentData): DocumentData {
  return {
    quizId,
    courseId: typeof quiz.courseId === "string" ? quiz.courseId : "",
    lessonId: typeof quiz.lessonId === "string" ? quiz.lessonId : null,
    type: quiz.type === "final" ? "final" : "lesson",
    activeAttemptId: null,
    activeDeadlineAt: null,
    lastAttemptAt: null,
    cycleAttemptsUsed: 0,
    cycleNumber: 1,
    cooldownUntil: null,
    cooldownReason: null,
    bestCorrectCount: null,
    bestScorePercent: null,
    totalAttempts: 0,
    passedAt: null,
    updatedAt: null,
  };
}

/**
 * Normalizes existing quiz-state fields with defaults.
 *
 * @param {DocumentData | null} data - Stored state data.
 * @param {string} quizId - Quiz ID.
 * @param {DocumentData} quiz - Quiz definition.
 * @return {DocumentData} Complete quiz state.
 */
function normalizeQuizState(
  data: DocumentData | null,
  quizId: string,
  quiz: DocumentData
): DocumentData {
  const base = defaultQuizState(quizId, quiz);
  const source = data ?? {};
  const cycleNumber = source.cycleNumber;
  const attemptsUsed = source.cycleAttemptsUsed;
  const totalAttempts = source.totalAttempts;
  return {
    quizId,
    courseId: typeof source.courseId === "string" ?
      source.courseId :
      base.courseId,
    lessonId: typeof source.lessonId === "string" || source.lessonId === null ?
      source.lessonId :
      base.lessonId,
    type: source.type === "final" || source.type === "lesson" ?
      source.type :
      base.type,
    activeAttemptId: typeof source.activeAttemptId === "string" ?
      source.activeAttemptId :
      null,
    activeDeadlineAt: source.activeDeadlineAt ?? null,
    lastAttemptAt: source.lastAttemptAt ?? null,
    cycleAttemptsUsed: Number.isInteger(attemptsUsed) &&
      (attemptsUsed as number) >= 0 ?
      Math.min(attemptsUsed as number, MAX_ATTEMPTS_DEFAULT) :
      0,
    cycleNumber: Number.isInteger(cycleNumber) &&
      (cycleNumber as number) >= 1 ?
      cycleNumber as number :
      1,
    cooldownUntil: source.cooldownUntil ?? null,
    cooldownReason: typeof source.cooldownReason === "string" ?
      source.cooldownReason :
      null,
    bestCorrectCount: Number.isInteger(source.bestCorrectCount) ?
      source.bestCorrectCount as number :
      null,
    bestScorePercent: Number.isInteger(source.bestScorePercent) ?
      source.bestScorePercent as number :
      null,
    totalAttempts: Number.isInteger(totalAttempts) &&
      (totalAttempts as number) >= 0 ?
      totalAttempts as number :
      0,
    passedAt: source.passedAt ?? null,
    updatedAt: source.updatedAt ?? null,
  };
}

/**
 * Creates a default course-progress document for course-01.
 *
 * @param {string} courseId - Course ID.
 * @param {string} version - Content version.
 * @param {Timestamp} now - Server timestamp.
 * @return {DocumentData} Course progress document.
 */
function defaultCourseProgress(
  courseId: string,
  version: string,
  now: Timestamp
): DocumentData {
  return {
    courseId,
    order: Math.max(1, courseNumber(courseId)),
    status: "unlocked",
    unlockedAt: now,
    unlockSource: "default",
    unlockedByAttemptId: null,
    completedAt: null,
    finalPassedAt: null,
    finalBestScore: null,
    finalBestTotal: 20,
    contentVersion: version,
    updatedAt: now,
  };
}

/**
 * Extracts the singular correct option from a bank question.
 *
 * @param {DocumentData} question - Bank question data.
 * @return {string | null} Correct option ID or null.
 */
function correctOptionId(question: DocumentData): string | null {
  if (typeof question.correctOptionId === "string" &&
    question.correctOptionId.length > 0) {
    return question.correctOptionId;
  }
  if (Array.isArray(question.correctOptionIds) &&
    typeof question.correctOptionIds[0] === "string") {
    return question.correctOptionIds[0];
  }
  return null;
}

/**
 * Extracts the selected option from a stored answer.
 *
 * @param {unknown} answer - Stored answer value.
 * @return {string | null} Selected option ID.
 */
function selectedOptionIdFromAnswer(answer: unknown): string | null {
  if (!answer) {
    return null;
  }
  if (Array.isArray(answer)) {
    return typeof answer[0] === "string" ? answer[0] : null;
  }
  if (isPlainObject(answer) && typeof answer.selectedOptionId === "string") {
    return answer.selectedOptionId;
  }
  return null;
}

/**
 * Reads the current acknowledged answer object for revision checks.
 *
 * @param {DocumentData} attempt - Attempt data.
 * @param {string} questionId - Question ID.
 * @return {AcknowledgedAnswer | null} Acknowledged answer view.
 */
function acknowledgedAnswerFor(
  attempt: DocumentData,
  questionId: string
): AcknowledgedAnswer | null {
  const answers = isPlainObject(attempt.answers) ? attempt.answers : {};
  const raw = answers[questionId];
  if (!isPlainObject(raw)) {
    return null;
  }
  if (typeof raw.selectedOptionId !== "string" ||
    !Number.isInteger(raw.answerRevision) ||
    (raw.answerRevision as number) < 1) {
    return null;
  }
  const savedAt = toIso(raw.savedAt);
  if (savedAt === null) {
    return null;
  }
  return {
    selectedOptionId: raw.selectedOptionId,
    answerRevision: raw.answerRevision as number,
    savedAt,
  };
}

/**
 * Builds a delivered question without answer key or explanation.
 *
 * @param {string} questionId - Question ID.
 * @param {DocumentData} question - Bank question data.
 * @param {number} questionIndex - Position in fixed draw.
 * @param {unknown} optionOrder - Stored option order.
 * @return {DeliveredQuestion} Sanitized question.
 */
function buildDeliveredQuestion(
  questionId: string,
  question: DocumentData,
  questionIndex: number,
  optionOrder: unknown
): DeliveredQuestion {
  const rawOptions = Array.isArray(question.options) ? question.options : [];
  const byId = new Map<string, DocumentData>();
  const rawOrder: string[] = [];
  for (const raw of rawOptions) {
    if (!isPlainObject(raw) || typeof raw.optionId !== "string") {
      continue;
    }
    if (!byId.has(raw.optionId)) {
      byId.set(raw.optionId, raw);
      rawOrder.push(raw.optionId);
    }
  }
  const orderedIds: string[] = [];
  if (Array.isArray(optionOrder)) {
    for (const id of optionOrder) {
      if (typeof id === "string" && byId.has(id) && !orderedIds.includes(id)) {
        orderedIds.push(id);
      }
    }
  }
  for (const id of rawOrder) {
    if (!orderedIds.includes(id)) {
      orderedIds.push(id);
    }
  }
  if (orderedIds.length < 2) {
    throw new AssessmentError("SERVICE_UNAVAILABLE");
  }
  return {
    questionIndex,
    questionId,
    type: question.type === "true_false" ? "true_false" : "mcq",
    prompt: localized(question.prompt),
    options: orderedIds.map((id) => ({
      optionId: id,
      text: localized(byId.get(id)?.text),
    })),
  };
}

/**
 * Returns the stored option order for one question.
 *
 * @param {DocumentData} attempt - Attempt data.
 * @param {string} questionId - Question ID.
 * @return {unknown} Stored option order.
 */
function optionOrderFor(attempt: DocumentData, questionId: string): unknown {
  const draw = isPlainObject(attempt.draw) ? attempt.draw : {};
  const order = draw.optionOrder;
  if (isPlainObject(order)) {
    return order[questionId];
  }
  return undefined;
}

/**
 * Shuffles an array with cryptographic randomness.
 *
 * @param {T[]} input - Input values.
 * @return {T[]} Shuffled copy.
 */
function shuffled<T>(input: T[]): T[] {
  const result = [...input];
  for (let index = result.length - 1; index > 0; index -= 1) {
    const swapIndex = randomInt(index + 1);
    const temporary = result[index];
    result[index] = result[swapIndex];
    result[swapIndex] = temporary;
  }
  return result;
}

/**
 * Selects a non-repeating draw from the bank and shuffles option orders.
 *
 * @param {DocumentData} quiz - Quiz definition.
 * @param {object[]} bankQuestions - Bank question records.
 * @return {object} Draw and question lookup.
 */
function selectDraw(
  quiz: DocumentData,
  bankQuestions: {id: string; data: DocumentData}[]
): {
  questionIds: string[];
  optionOrder: Record<string, string[]>;
  questions: Map<string, DocumentData>;
} {
  const count = quiz.questionCount;
  if (!Number.isInteger(count) || (count as number) < 1) {
    throw new AssessmentError("SERVICE_UNAVAILABLE");
  }
  const questions = new Map<string, DocumentData>();
  for (const entry of bankQuestions) {
    questions.set(entry.id, entry.data);
  }
  const allIds = [...questions.keys()];
  if (allIds.length < (count as number)) {
    throw new AssessmentError("SERVICE_UNAVAILABLE");
  }
  const questionIds = shuffled(allIds).slice(0, count as number);
  const optionOrder: Record<string, string[]> = {};
  for (const questionId of questionIds) {
    const question = questions.get(questionId) ?? {};
    const rawOptions = Array.isArray(question.options) ? question.options : [];
    const optionIds: string[] = [];
    for (const option of rawOptions) {
      if (isPlainObject(option) && typeof option.optionId === "string" &&
        !optionIds.includes(option.optionId)) {
        optionIds.push(option.optionId);
      }
    }
    if (optionIds.length < 2) {
      throw new AssessmentError("SERVICE_UNAVAILABLE");
    }
    optionOrder[questionId] = shuffled(optionIds);
  }
  return {questionIds, optionOrder, questions};
}

/**
 * Generates a ULID-like 26-character attempt ID.
 *
 * @param {number} nowMs - Current epoch milliseconds.
 * @return {string} Unique ID.
 */
function generateUlid(nowMs: number): string {
  let time = Math.max(0, Math.floor(nowMs));
  const timeChars = new Array<string>(10);
  for (let index = 9; index >= 0; index -= 1) {
    timeChars[index] = ULID_CHARS[time % 32];
    time = Math.floor(time / 32);
  }
  const randomChars = new Array<string>(16);
  for (let index = 0; index < 16; index += 1) {
    randomChars[index] = ULID_CHARS[randomInt(32)];
  }
  return timeChars.join("") + randomChars.join("");
}

/**
 * Loads all documents needed to grade and finalize an attempt.
 *
 * @param {Transaction} tx - Active transaction.
 * @param {Firestore} db - Firestore instance.
 * @param {string} uid - Owner UID.
 * @param {DocumentData} attempt - Attempt document.
 * @return {Promise<object>} Read context.
 */
async function loadTerminalContext(
  tx: Transaction,
  db: Firestore,
  uid: string,
  attempt: DocumentData
): Promise<{
  questions: Map<string, DocumentData>;
  lessonSnap: DocumentSnapshot | null;
  lessonProgressSnap: DocumentSnapshot | null;
  courseProgressSnap: DocumentSnapshot | null;
  nextCourseProgressSnap: DocumentSnapshot | null;
}> {
  const version = String(attempt.contentVersion ?? "");
  const quizId = String(attempt.quizId ?? "");
  if (version.length === 0 || quizId.length === 0) {
    throw new AssessmentError("SERVICE_UNAVAILABLE");
  }
  const questionsSnap = await tx.get(
    db.collection(`contentVersions/${version}/quizBanks/${quizId}/questions`)
  );
  const questions = new Map<string, DocumentData>();
  for (const document of questionsSnap.docs) {
    questions.set(document.id, document.data());
  }
  let lessonSnap: DocumentSnapshot | null = null;
  let lessonProgressSnap: DocumentSnapshot | null = null;
  let courseProgressSnap: DocumentSnapshot | null = null;
  let nextCourseProgressSnap: DocumentSnapshot | null = null;
  if (attempt.type === "lesson") {
    const lessonId = String(attempt.lessonId ?? "");
    const courseId = String(attempt.courseId ?? "");
    if (lessonId.length === 0 || courseId.length === 0) {
      throw new AssessmentError("SERVICE_UNAVAILABLE");
    }
    lessonSnap = await tx.get(
      db.doc(
        `contentVersions/${version}/courses/${courseId}/lessons/${lessonId}`
      )
    );
    lessonProgressSnap = await tx.get(
      db.doc(`users/${uid}/lessonProgress/${lessonId}`)
    );
  } else if (attempt.type === "final") {
    const courseId = String(attempt.courseId ?? "");
    if (courseId.length === 0) {
      throw new AssessmentError("SERVICE_UNAVAILABLE");
    }
    courseProgressSnap = await tx.get(
      db.doc(`users/${uid}/courseProgress/${courseId}`)
    );
    const next = nextCourseId(courseId);
    if (next) {
      nextCourseProgressSnap = await tx.get(
        db.doc(`users/${uid}/courseProgress/${next}`)
      );
    }
  }
  return {
    questions,
    lessonSnap,
    lessonProgressSnap,
    courseProgressSnap,
    nextCourseProgressSnap,
  };
}

/**
 * Grades an attempt from server-acknowledged answers only.
 *
 * @param {DocumentData} attempt - Attempt document.
 * @param {Map<string, DocumentData>} questions - Bank questions.
 * @param {number} nowMs - Server time.
 * @param {"finalized" | "expired"} forcedStatus - Forced terminal status.
 * @return {object} Grade and review.
 */
function gradeAttempt(
  attempt: DocumentData,
  questions: Map<string, DocumentData>,
  nowMs: number,
  forcedStatus: "finalized" | "expired"
): {
  status: "finalized" | "expired";
  finalizedAt: Timestamp;
  correctCount: number;
  questionCount: number;
  scorePercent: number;
  passed: boolean;
  review: ReviewItem[];
} {
  const draw = isPlainObject(attempt.draw) ? attempt.draw : {};
  const drawIds = Array.isArray(draw.questionIds) ?
    draw.questionIds.filter((id): id is string => typeof id === "string") :
    [];
  const answers = isPlainObject(attempt.answers) ? attempt.answers : {};
  const review: ReviewItem[] = [];
  let correctCount = 0;
  for (const questionId of drawIds) {
    const question = questions.get(questionId);
    if (!question) {
      throw new AssessmentError("SERVICE_UNAVAILABLE");
    }
    const answerKey = correctOptionId(question);
    if (answerKey === null) {
      throw new AssessmentError("SERVICE_UNAVAILABLE");
    }
    const selectedOptionId = selectedOptionIdFromAnswer(answers[questionId]);
    const isCorrect = selectedOptionId !== null &&
      selectedOptionId === answerKey;
    if (isCorrect) {
      correctCount += 1;
    }
    review.push({
      questionId,
      selectedOptionId,
      correctOptionId: answerKey,
      isCorrect,
      explanation: localized(question.explanation),
    });
  }
  const total = drawIds.length > 0 ?
    drawIds.length :
    (Number.isInteger(attempt.questionCount) ?
      attempt.questionCount as number :
      0);
  if (total < 1) {
    throw new AssessmentError("SERVICE_UNAVAILABLE");
  }
  const passingScore = Number.isInteger(attempt.passingScore) ?
    attempt.passingScore as number :
    Math.ceil(total * 0.7);
  const passed = correctCount >= passingScore;
  const scorePercent = Math.round((correctCount / total) * 100);
  const finalizedAt = Timestamp.fromMillis(nowMs);
  return {
    status: forcedStatus,
    finalizedAt,
    correctCount,
    questionCount: total,
    scorePercent,
    passed,
    review,
  };
}

/**
 * Sanitizes a stored review for a terminal attempt.
 *
 * @param {unknown} review - Stored review array.
 * @return {ReviewItem[]} Sanitized review.
 */
function sanitizeStoredReview(review: unknown): ReviewItem[] {
  if (!Array.isArray(review)) {
    return [];
  }
  const result: ReviewItem[] = [];
  for (const raw of review) {
    if (!isPlainObject(raw) || typeof raw.questionId !== "string") {
      continue;
    }
    const selected = typeof raw.selectedOptionId === "string" ?
      raw.selectedOptionId :
      (Array.isArray(raw.selectedOptionIds) &&
        typeof raw.selectedOptionIds[0] === "string" ?
        raw.selectedOptionIds[0] :
        null);
    const correct = typeof raw.correctOptionId === "string" ?
      raw.correctOptionId :
      (Array.isArray(raw.correctOptionIds) &&
        typeof raw.correctOptionIds[0] === "string" ?
        raw.correctOptionIds[0] :
        "");
    result.push({
      questionId: raw.questionId,
      selectedOptionId: selected,
      correctOptionId: correct,
      isCorrect: Boolean(raw.isCorrect),
      explanation: localized(raw.explanation),
    });
  }
  return result;
}

/**
 * Builds a finish response from an already terminal attempt.
 *
 * @param {DocumentData} attempt - Stored attempt.
 * @param {string} fallbackId - Attempt document ID.
 * @return {FinishQuizView} Stored result.
 */
function finishResponseFromAttempt(
  attempt: DocumentData,
  fallbackId: string
): FinishQuizView {
  return {
    attemptId: typeof attempt.attemptId === "string" ?
      attempt.attemptId :
      fallbackId,
    quizId: typeof attempt.quizId === "string" ? attempt.quizId : "",
    status: attempt.status === "expired" ? "expired" : "finalized",
    correctCount: Number.isInteger(attempt.correctCount) ?
      attempt.correctCount as number :
      0,
    questionCount: Number.isInteger(attempt.questionCount) ?
      attempt.questionCount as number :
      0,
    scorePercent: Number.isInteger(attempt.scorePercent) ?
      attempt.scorePercent as number :
      0,
    passed: Boolean(attempt.passed),
    finalizedAt: toIsoRequired(
      attempt.finalizedAt ?? attempt.gradedAt ?? attempt.updatedAt
    ),
    review: sanitizeStoredReview(attempt.review),
  };
}

/**
 * Writes terminal grading and all atomic progress/state updates.
 *
 * @param {Transaction} tx - Active transaction.
 * @param {Firestore} db - Firestore instance.
 * @param {string} uid - Owner UID.
 * @param {DocumentReference} attemptRef - Attempt reference.
 * @param {DocumentData} attempt - Attempt data.
 * @param {DocumentReference} stateRef - Quiz-state reference.
 * @param {DocumentData | null} stateData - Existing state data.
 * @param {object} grade - Computed grade.
 * @param {object} loaded - Preloaded context.
 * @param {number} nowMs - Server time.
 * @param {object} [options] - Optional finalize key.
 * @return {FinishQuizView} Finish response data.
 */
function applyTerminalWrites(
  tx: Transaction,
  db: Firestore,
  uid: string,
  attemptRef: DocumentReference,
  attempt: DocumentData,
  stateRef: DocumentReference,
  stateData: DocumentData | null,
  grade: ReturnType<typeof gradeAttempt>,
  loaded: {
    questions: Map<string, DocumentData>;
    lessonSnap: DocumentSnapshot | null;
    lessonProgressSnap: DocumentSnapshot | null;
    courseProgressSnap: DocumentSnapshot | null;
    nextCourseProgressSnap: DocumentSnapshot | null;
  },
  nowMs: number,
  options: {finalizeKey?: string} = {}
): FinishQuizView {
  const attemptId = typeof attempt.attemptId === "string" ?
    attempt.attemptId :
    attemptRef.id;
  const finalizedAt = grade.finalizedAt;
  const attemptUpdate: DocumentData = {
    status: grade.status,
    finalizedAt,
    gradedAt: finalizedAt,
    gradingVersion: "g1",
    correctCount: grade.correctCount,
    scorePercent: grade.scorePercent,
    passed: grade.passed,
    review: grade.review,
    updatedAt: finalizedAt,
  };
  if (options.finalizeKey !== undefined) {
    attemptUpdate.finalizeIdempotencyKey = options.finalizeKey;
  }
  tx.update(attemptRef, attemptUpdate);

  const source = stateData ?? {};
  const existingPassedAt = source.passedAt ?? null;
  let passedAt = existingPassedAt;
  let cooldownUntil = source.cooldownUntil ?? null;
  let cooldownReason = typeof source.cooldownReason === "string" ?
    source.cooldownReason :
    null;
  let cycleAttemptsUsed = Number.isInteger(source.cycleAttemptsUsed) ?
    source.cycleAttemptsUsed as number :
    (Number.isInteger(attempt.attemptNumberInCycle) ?
      attempt.attemptNumberInCycle as number :
      0);
  const attemptNumber = Number.isInteger(attempt.attemptNumberInCycle) ?
    attempt.attemptNumberInCycle as number :
    0;
  if (grade.passed) {
    passedAt = existingPassedAt ?? finalizedAt;
    cooldownUntil = null;
    cooldownReason = null;
    cycleAttemptsUsed = 0;
  } else if (cycleAttemptsUsed >= MAX_ATTEMPTS_DEFAULT ||
    attemptNumber >= MAX_ATTEMPTS_DEFAULT) {
    cooldownUntil = Timestamp.fromMillis(nowMs + COOLDOWN_MS);
    cooldownReason = "threeFailures";
  }
  const existingBest = Number.isInteger(source.bestCorrectCount) ?
    source.bestCorrectCount as number :
    null;
  const bestCorrectCount = existingBest === null ||
    grade.correctCount > existingBest ?
    grade.correctCount :
    existingBest;
  const bestScorePercent = existingBest === null ||
    grade.correctCount > existingBest ?
    grade.scorePercent :
    (Number.isInteger(source.bestScorePercent) ?
      source.bestScorePercent as number :
      grade.scorePercent);
  const activeMatches = source.activeAttemptId === attemptId;
  const cycleNumber = Number.isInteger(source.cycleNumber) &&
    (source.cycleNumber as number) >= 1 ?
    source.cycleNumber as number :
    (Number.isInteger(attempt.cycleNumber) &&
      (attempt.cycleNumber as number) >= 1 ?
      attempt.cycleNumber as number :
      1);
  const stateUpdate: DocumentData = {
    quizId: typeof source.quizId === "string" ?
      source.quizId :
      String(attempt.quizId ?? stateRef.id),
    courseId: typeof source.courseId === "string" ?
      source.courseId :
      String(attempt.courseId ?? ""),
    lessonId: typeof source.lessonId === "string" || source.lessonId === null ?
      source.lessonId :
      (typeof attempt.lessonId === "string" ? attempt.lessonId : null),
    type: source.type === "final" || source.type === "lesson" ?
      source.type :
      (attempt.type === "final" ? "final" : "lesson"),
    activeAttemptId: activeMatches ?
      null :
      (typeof source.activeAttemptId === "string" ?
        source.activeAttemptId :
        null),
    activeDeadlineAt: activeMatches ?
      null :
      (source.activeDeadlineAt ?? null),
    lastAttemptAt: source.lastAttemptAt ?? attempt.startedAt ?? null,
    cycleAttemptsUsed: Math.min(cycleAttemptsUsed, MAX_ATTEMPTS_DEFAULT),
    cycleNumber,
    cooldownUntil,
    cooldownReason,
    bestCorrectCount,
    bestScorePercent,
    totalAttempts: Number.isInteger(source.totalAttempts) &&
      (source.totalAttempts as number) >= 0 ?
      source.totalAttempts as number :
      (attemptNumber > 0 ? attemptNumber : 1),
    passedAt,
    updatedAt: finalizedAt,
  };
  tx.set(stateRef, stateUpdate);

  if (attempt.type === "lesson" &&
    typeof attempt.lessonId === "string" &&
    attempt.lessonId.length > 0) {
    const existing = loaded.lessonProgressSnap?.exists ?
      loaded.lessonProgressSnap.data() ?? {} :
      {};
    const lessonData = loaded.lessonSnap?.exists ?
      loaded.lessonSnap.data() ?? {} :
      {};
    const checkpointPassed = Boolean(existing.checkpointPassed);
    const lessonQuizPassed = Boolean(existing.lessonQuizPassed) ||
      grade.passed;
    const existingBestLesson = Number.isInteger(
      existing.lessonQuizBestScore
    ) ?
      existing.lessonQuizBestScore as number :
      null;
    const lessonQuizBestScore = existingBestLesson === null ||
      grade.correctCount > existingBestLesson ?
      grade.correctCount :
      existingBestLesson;
    const isCompleted = checkpointPassed && lessonQuizPassed;
    const completedAt = existing.completedAt ??
      (isCompleted ? finalizedAt : null);
    const lessonOrder = Number.isInteger(existing.lessonOrder) ?
      existing.lessonOrder as number :
      (Number.isInteger(lessonData.order) ?
        lessonData.order as number :
        lessonOrderFromId(attempt.lessonId));
    const courseId = typeof existing.courseId === "string" ?
      existing.courseId :
      String(attempt.courseId ?? "");
    tx.set(db.doc(`users/${uid}/lessonProgress/${attempt.lessonId}`), {
      lessonId: attempt.lessonId,
      courseId,
      lessonOrder,
      checkpointPassed,
      checkpointPassedAt: existing.checkpointPassedAt ?? null,
      checkpointContentVersion:
        typeof existing.checkpointContentVersion === "string" ?
          existing.checkpointContentVersion :
          null,
      checkpointAnswerCount: Number.isInteger(existing.checkpointAnswerCount) ?
        existing.checkpointAnswerCount as number :
        0,
      isCompleted,
      completedAt,
      lessonQuizPassed,
      lessonQuizBestScore,
      lastAttemptId: attemptId,
      contentVersion: String(attempt.contentVersion ?? ""),
      updatedAt: finalizedAt,
    });
  }

  if (attempt.type === "final" && grade.passed) {
    const courseId = String(attempt.courseId ?? "");
    if (courseId.length === 0) {
      throw new AssessmentError("SERVICE_UNAVAILABLE");
    }
    const existing = loaded.courseProgressSnap?.exists ?
      loaded.courseProgressSnap.data() ?? {} :
      {};
    const existingBestFinal = Number.isInteger(existing.finalBestScore) ?
      existing.finalBestScore as number :
      null;
    const finalBestScore = existingBestFinal === null ||
      grade.correctCount > existingBestFinal ?
      grade.correctCount :
      existingBestFinal;
    const order = Number.isInteger(existing.order) ?
      existing.order as number :
      Math.max(1, courseNumber(courseId));
    tx.set(db.doc(`users/${uid}/courseProgress/${courseId}`), {
      courseId,
      order,
      status: "completed",
      unlockedAt: existing.unlockedAt ?? finalizedAt,
      unlockSource: typeof existing.unlockSource === "string" ?
        existing.unlockSource :
        "default",
      unlockedByAttemptId: existing.unlockedByAttemptId ?? null,
      completedAt: existing.completedAt ?? finalizedAt,
      finalPassedAt: existing.finalPassedAt ?? finalizedAt,
      finalBestScore,
      finalBestTotal: Number.isInteger(existing.finalBestTotal) ?
        existing.finalBestTotal as number :
        grade.questionCount,
      contentVersion: String(attempt.contentVersion ?? ""),
      updatedAt: finalizedAt,
    });
    const next = nextCourseId(courseId);
    if (next) {
      const nextExisting = loaded.nextCourseProgressSnap?.exists ?
        loaded.nextCourseProgressSnap.data() ?? null :
        null;
      if (nextExisting === null || nextExisting.status === "locked") {
        tx.set(db.doc(`users/${uid}/courseProgress/${next}`), {
          courseId: next,
          order: Math.max(1, courseNumber(next)),
          status: "unlocked",
          unlockedAt: nextExisting?.unlockedAt ?? finalizedAt,
          unlockSource: "finalPass",
          unlockedByAttemptId: attemptId,
          completedAt: nextExisting?.completedAt ?? null,
          finalPassedAt: nextExisting?.finalPassedAt ?? null,
          finalBestScore: Number.isInteger(nextExisting?.finalBestScore) ?
            nextExisting?.finalBestScore :
            null,
          finalBestTotal: Number.isInteger(nextExisting?.finalBestTotal) ?
            nextExisting?.finalBestTotal :
            20,
          contentVersion: String(attempt.contentVersion ?? ""),
          updatedAt: finalizedAt,
        });
      }
    }
  }

  return {
    attemptId,
    quizId: String(attempt.quizId ?? ""),
    status: grade.status,
    correctCount: grade.correctCount,
    questionCount: grade.questionCount,
    scorePercent: grade.scorePercent,
    passed: grade.passed,
    finalizedAt: toIsoRequired(finalizedAt),
    review: grade.review,
  };
}

/**
 * Maps an internal error to a stable result envelope.
 *
 * @param {unknown} error - Thrown value.
 * @return {AssessmentResult<never>} Failure result.
 */
function toFailure(error: unknown): AssessmentResult<never> {
  if (error instanceof AssessmentError) {
    const result: AssessmentResult<never> = {
      ok: false,
      code: error.code,
    };
    if (error.details !== undefined) {
      result.details = error.details;
    }
    return result;
  }
  return {ok: false, code: "SERVICE_UNAVAILABLE"};
}

/**
 * Returns the attempt document reference.
 *
 * @param {Firestore} db - Firestore instance.
 * @param {string} uid - Owner UID.
 * @param {string} attemptId - Attempt ID.
 * @return {DocumentReference} Attempt reference.
 */
function attemptRef(
  db: Firestore,
  uid: string,
  attemptId: string
): DocumentReference {
  return db.collection("users").doc(uid).collection("attempts")
    .doc(attemptId);
}

/**
 * Returns the quiz-state document reference.
 *
 * @param {Firestore} db - Firestore instance.
 * @param {string} uid - Owner UID.
 * @param {string} quizId - Quiz ID.
 * @return {DocumentReference} Quiz-state reference.
 */
function quizStateRef(
  db: Firestore,
  uid: string,
  quizId: string
): DocumentReference {
  return db.collection("users").doc(uid).collection("quizState").doc(quizId);
}

/**
 * Validates a checkpoint submission request.
 *
 * @param {unknown} input - Raw request body.
 * @return {object | null} Validated request or null.
 */
function validateCheckpointInput(input: unknown): {
  checkpointId: string;
  lessonId: string;
  selectedOptionId: string;
  idempotencyKey: string;
} | null {
  if (!isPlainObject(input)) {
    return null;
  }
  const required = [
    "checkpointId", "lessonId", "selectedOptionId", "idempotencyKey",
  ];
  if (!hasExactKeys(input, required, required)) {
    return null;
  }
  if (!isIdString(input.checkpointId) ||
    !isIdString(input.lessonId) ||
    !isIdString(input.selectedOptionId) ||
    !isUuid(input.idempotencyKey)) {
    return null;
  }
  return {
    checkpointId: input.checkpointId,
    lessonId: input.lessonId,
    selectedOptionId: input.selectedOptionId,
    idempotencyKey: input.idempotencyKey,
  };
}

/**
 * Validates a start-quiz request.
 *
 * @param {unknown} input - Raw request body.
 * @return {object | null} Validated request or null.
 */
function validateStartInput(input: unknown): {
  quizId: string;
  idempotencyKey: string;
} | null {
  if (!isPlainObject(input)) {
    return null;
  }
  const required = ["quizId", "idempotencyKey"];
  if (!hasExactKeys(input, required, required)) {
    return null;
  }
  if (!isIdString(input.quizId) || !isUuid(input.idempotencyKey)) {
    return null;
  }
  return {
    quizId: input.quizId,
    idempotencyKey: input.idempotencyKey,
  };
}

/**
 * Validates a save-answer request.
 *
 * @param {unknown} input - Raw request body.
 * @return {object | null} Validated request or null.
 */
function validateSaveInput(input: unknown): {
  attemptId: string;
  questionId: string;
  selectedOptionId: string;
  expectedRevision: number;
  idempotencyKey: string;
} | null {
  if (!isPlainObject(input)) {
    return null;
  }
  const required = [
    "attemptId", "questionId", "selectedOptionId",
    "expectedRevision", "idempotencyKey",
  ];
  if (!hasExactKeys(input, required, required)) {
    return null;
  }
  if (!isIdString(input.attemptId) ||
    !isIdString(input.questionId) ||
    !isIdString(input.selectedOptionId) ||
    !Number.isInteger(input.expectedRevision) ||
    (input.expectedRevision as number) < 0 ||
    !isUuid(input.idempotencyKey)) {
    return null;
  }
  return {
    attemptId: input.attemptId,
    questionId: input.questionId,
    selectedOptionId: input.selectedOptionId,
    expectedRevision: input.expectedRevision as number,
    idempotencyKey: input.idempotencyKey,
  };
}

/**
 * Validates a finish-quiz request.
 *
 * @param {unknown} input - Raw request body.
 * @return {object | null} Validated request or null.
 */
function validateFinishInput(input: unknown): {
  attemptId: string;
  idempotencyKey: string;
} | null {
  if (!isPlainObject(input)) {
    return null;
  }
  const required = ["attemptId", "idempotencyKey"];
  if (!hasExactKeys(input, required, required)) {
    return null;
  }
  if (!isIdString(input.attemptId) || !isUuid(input.idempotencyKey)) {
    return null;
  }
  return {
    attemptId: input.attemptId,
    idempotencyKey: input.idempotencyKey,
  };
}

/**
 * Validates a get-quiz-status query view.
 *
 * @param {unknown} input - Raw query values.
 * @return {object | null} Validated query or null.
 */
function validateStatusInput(input: unknown): {
  quizId: string;
  questionIndex: number;
} | null {
  if (!isPlainObject(input)) {
    return null;
  }
  if (!isIdString(input.quizId)) {
    return null;
  }
  let index = 0;
  if (input.questionIndex !== undefined) {
    const raw = input.questionIndex;
    if (typeof raw === "number") {
      if (!Number.isInteger(raw) || raw < 0) {
        return null;
      }
      index = raw;
    } else if (typeof raw === "string" && /^\d+$/.test(raw)) {
      const parsed = Number(raw);
      if (!Number.isSafeInteger(parsed) || parsed < 0) {
        return null;
      }
      index = parsed;
    } else {
      return null;
    }
  }
  return {
    quizId: input.quizId,
    questionIndex: index,
  };
}

// -------------------------------------------
// submitCheckpointAnswer
// -------------------------------------------

/**
 * Grades one checkpoint attempt and updates lesson progress idempotently.
 *
 * @param {string} uid - Verified student UID.
 * @param {unknown} input - Raw request body.
 * @return {Promise<AssessmentResult<CheckpointAnswerView>>} Result.
 */
export async function submitCheckpointAnswer(
  uid: string,
  input: unknown
): Promise<AssessmentResult<CheckpointAnswerView>> {
  const request = validateCheckpointInput(input);
  if (!request) {
    return {ok: false, code: "INVALID_REQUEST"};
  }
  const db = getFirestore();
  const operation = "submitCheckpointAnswer";
  const hash = requestHash(request);
  try {
    const data = await db.runTransaction(async (transaction) => {
      const nowMs = Date.now();
      const now = Timestamp.fromMillis(nowMs);
      await requireActiveStudent(transaction, db, uid);
      const idempotency = await checkIdempotency(
        transaction,
        db,
        uid,
        operation,
        request.idempotencyKey,
        hash,
        nowMs
      );
      if (idempotency.replay !== undefined) {
        return idempotency.replay as CheckpointAnswerView;
      }
      const version = await readActiveVersion(transaction, db);
      const courseId = courseIdFromLessonId(request.lessonId);
      const lessonRef = db.doc(
        `contentVersions/${version}/courses/${courseId}/lessons/` +
        request.lessonId
      );
      const lessonSnap = await transaction.get(lessonRef);
      if (!lessonSnap.exists) {
        throw new AssessmentError("NOT_FOUND");
      }
      const lesson = lessonSnap.data() ?? {};
      const checkpoint = isPlainObject(lesson.checkpoint) ?
        lesson.checkpoint :
        {};
      if (checkpoint.checkpointId !== request.checkpointId) {
        throw new AssessmentError("NOT_FOUND");
      }
      const publicOptions = Array.isArray(checkpoint.options) ?
        checkpoint.options :
        [];
      const optionIds = publicOptions
        .filter((option) => isPlainObject(option))
        .map((option) => option.optionId)
        .filter((id): id is string => typeof id === "string");
      const keyRef = db.doc(`${lessonRef.path}/private/checkpointKey`);
      const keySnap = await transaction.get(keyRef);
      if (!keySnap.exists) {
        throw new AssessmentError("NOT_FOUND");
      }
      const key = keySnap.data() ?? {};
      if (key.checkpointId !== request.checkpointId) {
        throw new AssessmentError("NOT_FOUND");
      }
      const courseProgressRef = db.doc(
        `users/${uid}/courseProgress/${courseId}`
      );
      const courseProgressSnap = await transaction.get(courseProgressRef);
      if (courseId !== "course-01" &&
        !courseAccessible(courseProgressSnap.exists ?
          courseProgressSnap.data() ?? null :
          null)) {
        throw new AssessmentError("FORBIDDEN");
      }
      if (!optionIds.includes(request.selectedOptionId)) {
        throw new AssessmentError("INVALID_REQUEST");
      }
      const answerKey = key.correctOptionId;
      if (typeof answerKey !== "string" || !optionIds.includes(answerKey)) {
        throw new AssessmentError("SERVICE_UNAVAILABLE");
      }
      const lessonProgressRef = db.doc(
        `users/${uid}/lessonProgress/${request.lessonId}`
      );
      const lessonProgressSnap = await transaction.get(lessonProgressRef);
      const existing = lessonProgressSnap.exists ?
        lessonProgressSnap.data() ?? {} :
        {};
      const correct = request.selectedOptionId === answerKey;
      const previouslyPassed = Boolean(existing.checkpointPassed);
      const checkpointPassed = previouslyPassed || correct;
      const checkpointPassedAt = existing.checkpointPassedAt ??
        (correct ? now : null);
      const checkpointContentVersion =
        typeof existing.checkpointContentVersion === "string" ?
          existing.checkpointContentVersion :
          (correct ? version : null);
      const answerCount = Number.isInteger(existing.checkpointAnswerCount) ?
        existing.checkpointAnswerCount as number :
        0;
      const lessonQuizPassed = Boolean(existing.lessonQuizPassed);
      const isCompleted = checkpointPassed && lessonQuizPassed;
      const completedAt = existing.completedAt ??
        (isCompleted ? now : null);
      const lessonOrder = Number.isInteger(existing.lessonOrder) ?
        existing.lessonOrder as number :
        (Number.isInteger(lesson.order) ?
          lesson.order as number :
          lessonOrderFromId(request.lessonId));
      const explanation = correct ? localized(key.explanation) : null;
      transaction.set(lessonProgressRef, {
        lessonId: request.lessonId,
        courseId,
        lessonOrder,
        checkpointPassed,
        checkpointPassedAt,
        checkpointContentVersion,
        checkpointAnswerCount: answerCount + 1,
        isCompleted,
        completedAt,
        lessonQuizPassed,
        lessonQuizBestScore: Number.isInteger(existing.lessonQuizBestScore) ?
          existing.lessonQuizBestScore as number :
          null,
        lastAttemptId: typeof existing.lastAttemptId === "string" ?
          existing.lastAttemptId :
          null,
        contentVersion: version,
        updatedAt: now,
      });
      if (courseId === "course-01" && !courseProgressSnap.exists) {
        transaction.set(
          courseProgressRef,
          defaultCourseProgress(courseId, version, now)
        );
      }
      const response: CheckpointAnswerView = {
        correct,
        checkpointPassed,
        contentVersion: version,
        explanation,
      };
      writeIdempotency(
        transaction,
        idempotency.ref,
        operation,
        hash,
        response,
        nowMs
      );
      return response;
    });
    return {ok: true, data};
  } catch (error) {
    return toFailure(error);
  }
}

// -------------------------------------------
// startQuiz
// -------------------------------------------

/**
 * Executes one start-or-resume transaction.
 *
 * @param {string} uid - Verified student UID.
 * @param {object} request - Validated request.
 * @param {string} hash - Canonical request hash.
 * @return {Promise<object>} Response outcome or retry sentinel.
 */
async function tryStartOrResume(
  uid: string,
  request: {quizId: string; idempotencyKey: string},
  hash: string
): Promise<{kind: "response"; response: StartQuizView} | {kind: "retry"}> {
  const db = getFirestore();
  const operation = "startQuiz";
  return db.runTransaction(async (transaction) => {
    const nowMs = Date.now();
    const now = Timestamp.fromMillis(nowMs);
    await requireActiveStudent(transaction, db, uid);
    const idempotency = await checkIdempotency(
      transaction,
      db,
      uid,
      operation,
      request.idempotencyKey,
      hash,
      nowMs
    );
    if (idempotency.replay !== undefined) {
      return {
        kind: "response",
        response: idempotency.replay as StartQuizView,
      };
    }
    const version = await readActiveVersion(transaction, db);
    const quiz = await readQuizDefinition(
      transaction,
      db,
      version,
      request.quizId
    );
    const quizCourseId = typeof quiz.courseId === "string" ?
      quiz.courseId :
      "";
    const drawCount = quiz.questionCount;
    const timeLimitMinutes = quiz.timeLimitMinutes;
    const passingScore = quiz.passingScore;
    if (quizCourseId.length === 0 ||
      !Number.isInteger(drawCount) || (drawCount as number) < 1 ||
      !Number.isInteger(timeLimitMinutes) ||
      (timeLimitMinutes as number) < 1 ||
      !Number.isInteger(passingScore) || (passingScore as number) < 0) {
      throw new AssessmentError("SERVICE_UNAVAILABLE");
    }
    const stateRef = quizStateRef(db, uid, request.quizId);
    const stateSnap = await transaction.get(stateRef);
    const state = normalizeQuizState(
      stateSnap.exists ? stateSnap.data() ?? null : null,
      request.quizId,
      quiz
    );

    if (typeof state.activeAttemptId === "string" &&
      state.activeAttemptId.length > 0) {
      const activeRef = attemptRef(db, uid, state.activeAttemptId);
      const activeSnap = await transaction.get(activeRef);
      if (activeSnap.exists) {
        const attempt = activeSnap.data() ?? {};
        if (attempt.uid !== uid) {
          throw new AssessmentError("FORBIDDEN");
        }
        if (attempt.status === "active") {
          if (attempt.quizId !== request.quizId) {
            throw new AssessmentError("STATE_CONFLICT");
          }
          const deadlineMs = toMillis(attempt.deadlineAt) ?? 0;
          if (nowMs < deadlineMs) {
            const draw = isPlainObject(attempt.draw) ? attempt.draw : {};
            const drawIds = Array.isArray(draw.questionIds) ?
              draw.questionIds :
              [];
            const firstId = typeof drawIds[0] === "string" ?
              drawIds[0] :
              null;
            if (!firstId) {
              throw new AssessmentError("SERVICE_UNAVAILABLE");
            }
            const questionRef = db.doc(
              `contentVersions/${attempt.contentVersion}/quizBanks/` +
              `${attempt.quizId}/questions/${firstId}`
            );
            const questionSnap = await transaction.get(questionRef);
            if (!questionSnap.exists) {
              throw new AssessmentError("SERVICE_UNAVAILABLE");
            }
            const response: StartQuizView = {
              attemptId: typeof attempt.attemptId === "string" ?
                attempt.attemptId :
                state.activeAttemptId,
              quizId: typeof attempt.quizId === "string" ?
                attempt.quizId :
                request.quizId,
              questionCount: Number.isInteger(attempt.questionCount) ?
                attempt.questionCount as number :
                drawCount as number,
              startedAt: toIsoRequired(attempt.startedAt),
              deadlineAt: toIsoRequired(attempt.deadlineAt),
              status: "active",
              question: buildDeliveredQuestion(
                firstId,
                questionSnap.data() ?? {},
                0,
                optionOrderFor(attempt, firstId)
              ),
            };
            writeIdempotency(
              transaction,
              idempotency.ref,
              operation,
              hash,
              response,
              nowMs
            );
            return {kind: "response", response};
          }
          const loaded = await loadTerminalContext(
            transaction,
            db,
            uid,
            attempt
          );
          const grade = gradeAttempt(
            attempt,
            loaded.questions,
            nowMs,
            "expired"
          );
          applyTerminalWrites(
            transaction,
            db,
            uid,
            activeRef,
            attempt,
            stateRef,
            state,
            grade,
            loaded,
            nowMs
          );
          return {kind: "retry"};
        }
      }
    }

    const courseProgressRef = db.doc(
      `users/${uid}/courseProgress/${quizCourseId}`
    );
    const courseProgressSnap = await transaction.get(courseProgressRef);
    if (quizCourseId !== "course-01" &&
      !courseAccessible(courseProgressSnap.exists ?
        courseProgressSnap.data() ?? null :
        null)) {
      throw new AssessmentError("FORBIDDEN");
    }
    if (quiz.type === "lesson") {
      const lessonId = typeof quiz.lessonId === "string" ?
        quiz.lessonId :
        "";
      if (lessonId.length === 0) {
        throw new AssessmentError("SERVICE_UNAVAILABLE");
      }
      const lessonProgressSnap = await transaction.get(
        db.doc(`users/${uid}/lessonProgress/${lessonId}`)
      );
      if (!lessonProgressSnap.exists ||
        lessonProgressSnap.data()?.checkpointPassed !== true) {
        throw new AssessmentError("FORBIDDEN");
      }
    }
    const cooldownMs = toMillis(state.cooldownUntil);
    if (cooldownMs !== null && nowMs < cooldownMs) {
      throw new AssessmentError("COOLDOWN_ACTIVE", {
        cooldownUntil: toIsoRequired(state.cooldownUntil),
      });
    }
    const maxAttempts = Number.isInteger(quiz.maxAttemptsPerCycle) &&
      (quiz.maxAttemptsPerCycle as number) > 0 ?
      quiz.maxAttemptsPerCycle as number :
      MAX_ATTEMPTS_DEFAULT;
    let cycleAttemptsUsed = Number.isInteger(state.cycleAttemptsUsed) ?
      state.cycleAttemptsUsed as number :
      0;
    let cycleNumber = Number.isInteger(state.cycleNumber) ?
      state.cycleNumber as number :
      1;
    if (cooldownMs !== null && nowMs >= cooldownMs) {
      cycleAttemptsUsed = 0;
      cycleNumber += 1;
    }
    if (cycleAttemptsUsed >= maxAttempts) {
      throw new AssessmentError("STATE_CONFLICT");
    }
    const attemptNumberInCycle = cycleAttemptsUsed + 1;
    const bankSnap = await transaction.get(
      db.collection(
        `contentVersions/${version}/quizBanks/${request.quizId}/questions`
      )
    );
    if (bankSnap.size === 0) {
      throw new AssessmentError("SERVICE_UNAVAILABLE");
    }
    const bankQuestions = bankSnap.docs.map((document) => ({
      id: document.id,
      data: document.data(),
    }));
    const draw = selectDraw(quiz, bankQuestions);
    const deadlineAt = Timestamp.fromMillis(
      nowMs + (timeLimitMinutes as number) * 60 * 1000
    );
    const attemptId = generateUlid(nowMs);
    const attemptReference = attemptRef(db, uid, attemptId);
    const attempt: DocumentData = {
      attemptId,
      uid,
      quizId: request.quizId,
      type: quiz.type === "final" ? "final" : "lesson",
      courseId: quizCourseId,
      lessonId: typeof quiz.lessonId === "string" ? quiz.lessonId : null,
      contentVersion: version,
      attemptNumberInCycle,
      cycleNumber,
      status: "active",
      startedAt: now,
      deadlineAt,
      timeLimitMinutes: timeLimitMinutes as number,
      questionCount: drawCount as number,
      passingScore: passingScore as number,
      draw: {
        questionIds: draw.questionIds,
        optionOrder: draw.optionOrder,
      },
      answers: {},
      answeredCount: 0,
      finalizedAt: null,
      gradedAt: null,
      gradingVersion: null,
      correctCount: null,
      scorePercent: null,
      passed: null,
      review: null,
      startIdempotencyKey: request.idempotencyKey,
      lastSaveIdempotencyKey: null,
      finalizeIdempotencyKey: null,
      saveCount: 0,
      lastSavedAt: null,
      voidReason: null,
      updatedAt: now,
    };
    transaction.set(attemptReference, attempt);
    transaction.set(stateRef, {
      quizId: request.quizId,
      courseId: quizCourseId,
      lessonId: attempt.lessonId,
      type: attempt.type,
      activeAttemptId: attemptId,
      activeDeadlineAt: deadlineAt,
      lastAttemptAt: now,
      cycleAttemptsUsed: attemptNumberInCycle,
      cycleNumber,
      cooldownUntil: null,
      cooldownReason: null,
      bestCorrectCount: state.bestCorrectCount ?? null,
      bestScorePercent: state.bestScorePercent ?? null,
      totalAttempts: (Number.isInteger(state.totalAttempts) ?
        state.totalAttempts as number :
        0) + 1,
      passedAt: state.passedAt ?? null,
      updatedAt: now,
    });
    if (quizCourseId === "course-01" && !courseProgressSnap.exists) {
      transaction.set(
        courseProgressRef,
        defaultCourseProgress(quizCourseId, version, now)
      );
    }
    const firstQuestionId = draw.questionIds[0];
    const response: StartQuizView = {
      attemptId,
      quizId: request.quizId,
      questionCount: drawCount as number,
      startedAt: toIsoRequired(now),
      deadlineAt: toIsoRequired(deadlineAt),
      status: "active",
      question: buildDeliveredQuestion(
        firstQuestionId,
        draw.questions.get(firstQuestionId) ?? {},
        0,
        draw.optionOrder[firstQuestionId]
      ),
    };
    writeIdempotency(
      transaction,
      idempotency.ref,
      operation,
      hash,
      response,
      nowMs
    );
    return {kind: "response", response};
  });
}

/**
 * Starts a new attempt or resumes the existing active attempt.
 *
 * @param {string} uid - Verified student UID.
 * @param {unknown} input - Raw request body.
 * @return {Promise<AssessmentResult<StartQuizView>>} Result.
 */
export async function startQuiz(
  uid: string,
  input: unknown
): Promise<AssessmentResult<StartQuizView>> {
  const request = validateStartInput(input);
  if (!request) {
    return {ok: false, code: "INVALID_REQUEST"};
  }
  const hash = requestHash(request);
  try {
    for (let attempt = 0; attempt < 3; attempt += 1) {
      const outcome = await tryStartOrResume(uid, request, hash);
      if (outcome.kind === "response") {
        return {ok: true, data: outcome.response};
      }
    }
    return {ok: false, code: "STATE_CONFLICT"};
  } catch (error) {
    return toFailure(error);
  }
}

// -------------------------------------------
// getQuizStatus
// -------------------------------------------

/**
 * Reads the active attempt status and one fixed-draw question.
 *
 * @param {string} uid - Verified student UID.
 * @param {unknown} input - Raw query values.
 * @return {Promise<AssessmentResult<QuizStatusView>>} Result.
 */
export async function getQuizStatus(
  uid: string,
  input: unknown
): Promise<AssessmentResult<QuizStatusView>> {
  const request = validateStatusInput(input);
  if (!request) {
    return {ok: false, code: "INVALID_REQUEST"};
  }
  const db = getFirestore();
  try {
    const data = await db.runTransaction(async (transaction) => {
      const nowMs = Date.now();
      await requireActiveStudent(transaction, db, uid);
      const version = await readActiveVersion(transaction, db);
      const quizRef = db.doc(
        `contentVersions/${version}/quizzes/${request.quizId}`
      );
      const quizSnap = await transaction.get(quizRef);
      if (!quizSnap.exists) {
        throw new AssessmentError("NOT_FOUND");
      }
      const stateRef = quizStateRef(db, uid, request.quizId);
      const stateSnap = await transaction.get(stateRef);
      if (!stateSnap.exists) {
        throw new AssessmentError("STATE_CONFLICT");
      }
      const state = stateSnap.data() ?? {};
      const activeId = typeof state.activeAttemptId === "string" ?
        state.activeAttemptId :
        "";
      if (activeId.length === 0) {
        throw new AssessmentError("STATE_CONFLICT");
      }
      const activeRef = attemptRef(db, uid, activeId);
      const attemptSnap = await transaction.get(activeRef);
      if (!attemptSnap.exists) {
        throw new AssessmentError("NOT_FOUND");
      }
      const attempt = attemptSnap.data() ?? {};
      if (attempt.uid !== uid) {
        throw new AssessmentError("FORBIDDEN");
      }
      if (attempt.quizId !== request.quizId) {
        throw new AssessmentError("STATE_CONFLICT");
      }
      if (attempt.status !== "active" &&
        attempt.status !== "finalized" &&
        attempt.status !== "expired") {
        throw new AssessmentError("STATE_CONFLICT");
      }
      const draw = isPlainObject(attempt.draw) ? attempt.draw : {};
      const drawIds = Array.isArray(draw.questionIds) ?
        draw.questionIds.filter((id): id is string => typeof id === "string") :
        [];
      if (drawIds.length === 0) {
        throw new AssessmentError("SERVICE_UNAVAILABLE");
      }
      if (request.questionIndex >= drawIds.length) {
        throw new AssessmentError("INVALID_REQUEST");
      }
      const questionId = drawIds[request.questionIndex];
      const deadlineMs = toMillis(attempt.deadlineAt) ?? 0;
      const terminalWrite = attempt.status === "active" &&
        nowMs >= deadlineMs;
      if (terminalWrite) {
        const loaded = await loadTerminalContext(
          transaction,
          db,
          uid,
          attempt
        );
        const question = loaded.questions.get(questionId);
        if (!question) {
          throw new AssessmentError("SERVICE_UNAVAILABLE");
        }
        const grade = gradeAttempt(
          attempt,
          loaded.questions,
          nowMs,
          "expired"
        );
        const delivered = buildDeliveredQuestion(
          questionId,
          question,
          request.questionIndex,
          optionOrderFor(attempt, questionId)
        );
        const acknowledged = acknowledgedAnswerFor(attempt, questionId);
        applyTerminalWrites(
          transaction,
          db,
          uid,
          activeRef,
          attempt,
          stateRef,
          state,
          grade,
          loaded,
          nowMs
        );
        const response: QuizStatusView = {
          attemptId: activeRef.id,
          quizId: request.quizId,
          status: "expired",
          deadlineAt: toIsoRequired(attempt.deadlineAt),
          question: delivered,
          acknowledgedAnswer: acknowledged,
        };
        return response;
      }
      const questionRef = db.doc(
        `contentVersions/${attempt.contentVersion}/quizBanks/` +
        `${attempt.quizId}/questions/${questionId}`
      );
      const questionSnap = await transaction.get(questionRef);
      if (!questionSnap.exists) {
        throw new AssessmentError("SERVICE_UNAVAILABLE");
      }
      const response: QuizStatusView = {
        attemptId: activeRef.id,
        quizId: request.quizId,
        status: attempt.status as "active" | "finalized" | "expired",
        deadlineAt: toIsoRequired(attempt.deadlineAt),
        question: buildDeliveredQuestion(
          questionId,
          questionSnap.data() ?? {},
          request.questionIndex,
          optionOrderFor(attempt, questionId)
        ),
        acknowledgedAnswer: acknowledgedAnswerFor(attempt, questionId),
      };
      return response;
    });
    return {ok: true, data};
  } catch (error) {
    return toFailure(error);
  }
}

// -------------------------------------------
// saveQuizAnswer
// -------------------------------------------

/**
 * Saves one revisioned answer while the attempt is active and before
 * the server deadline.
 *
 * @param {string} uid - Verified student UID.
 * @param {unknown} input - Raw request body.
 * @return {Promise<AssessmentResult<SaveQuizAnswerView>>} Result.
 */
export async function saveQuizAnswer(
  uid: string,
  input: unknown
): Promise<AssessmentResult<SaveQuizAnswerView>> {
  const request = validateSaveInput(input);
  if (!request) {
    return {ok: false, code: "INVALID_REQUEST"};
  }
  const db = getFirestore();
  const operation = "saveQuizAnswer";
  const hash = requestHash(request);
  try {
    const data = await db.runTransaction(async (transaction) => {
      const nowMs = Date.now();
      const now = Timestamp.fromMillis(nowMs);
      await requireActiveStudent(transaction, db, uid);
      const idempotency = await checkIdempotency(
        transaction,
        db,
        uid,
        operation,
        request.idempotencyKey,
        hash,
        nowMs
      );
      if (idempotency.replay !== undefined) {
        return idempotency.replay as SaveQuizAnswerView;
      }
      const reference = attemptRef(db, uid, request.attemptId);
      const attemptSnap = await transaction.get(reference);
      if (!attemptSnap.exists) {
        throw new AssessmentError("NOT_FOUND");
      }
      const attempt = attemptSnap.data() ?? {};
      if (attempt.uid !== uid) {
        throw new AssessmentError("FORBIDDEN");
      }
      if (attempt.status !== "active") {
        throw new AssessmentError("STATE_CONFLICT");
      }
      const deadlineMs = toMillis(attempt.deadlineAt);
      if (deadlineMs === null) {
        throw new AssessmentError("SERVICE_UNAVAILABLE");
      }
      if (nowMs >= deadlineMs) {
        throw new AssessmentError("STATE_CONFLICT");
      }
      const draw = isPlainObject(attempt.draw) ? attempt.draw : {};
      const drawIds = Array.isArray(draw.questionIds) ?
        draw.questionIds :
        [];
      if (!drawIds.includes(request.questionId)) {
        throw new AssessmentError("INVALID_REQUEST");
      }
      const quizId = typeof attempt.quizId === "string" ? attempt.quizId : "";
      if (quizId.length === 0) {
        throw new AssessmentError("SERVICE_UNAVAILABLE");
      }
      const stateRef = quizStateRef(db, uid, quizId);
      const stateSnap = await transaction.get(stateRef);
      if (!stateSnap.exists ||
        stateSnap.data()?.activeAttemptId !== request.attemptId) {
        throw new AssessmentError("STATE_CONFLICT");
      }
      const questionRef = db.doc(
        `contentVersions/${attempt.contentVersion}/quizBanks/` +
        `${attempt.quizId}/questions/${request.questionId}`
      );
      const questionSnap = await transaction.get(questionRef);
      if (!questionSnap.exists) {
        throw new AssessmentError("SERVICE_UNAVAILABLE");
      }
      const question = questionSnap.data() ?? {};
      const rawOptions = Array.isArray(question.options) ?
        question.options :
        [];
      const optionIds = rawOptions
        .filter((option) => isPlainObject(option))
        .map((option) => option.optionId)
        .filter((id): id is string => typeof id === "string");
      if (!optionIds.includes(request.selectedOptionId)) {
        throw new AssessmentError("INVALID_REQUEST");
      }
      const currentAnswer = acknowledgedAnswerFor(attempt, request.questionId);
      const currentRevision = currentAnswer === null ?
        0 :
        currentAnswer.answerRevision;
      if (request.expectedRevision !== currentRevision) {
        throw new AssessmentError("ANSWER_REVISION_CONFLICT", {
          currentAnswer,
          currentRevision,
        });
      }
      const nextRevision = request.expectedRevision + 1;
      const existingAnswers = isPlainObject(attempt.answers) ?
        {...attempt.answers} :
        {};
      existingAnswers[request.questionId] = {
        selectedOptionId: request.selectedOptionId,
        answerRevision: nextRevision,
        savedAt: now,
      };
      const saveCount = Number.isInteger(attempt.saveCount) ?
        attempt.saveCount as number :
        0;
      transaction.update(reference, {
        answers: existingAnswers,
        answeredCount: Object.keys(existingAnswers).length,
        lastSavedAt: now,
        saveCount: saveCount + 1,
        lastSaveIdempotencyKey: request.idempotencyKey,
        updatedAt: now,
      });
      const response: SaveQuizAnswerView = {
        attemptId: request.attemptId,
        questionId: request.questionId,
        selectedOptionId: request.selectedOptionId,
        answerRevision: nextRevision,
        savedAt: toIsoRequired(now),
      };
      writeIdempotency(
        transaction,
        idempotency.ref,
        operation,
        hash,
        response,
        nowMs
      );
      return response;
    });
    return {ok: true, data};
  } catch (error) {
    return toFailure(error);
  }
}

// -------------------------------------------
// finishQuiz
// -------------------------------------------

/**
 * Finalizes an attempt exactly once, grades acknowledged answers, and
 * updates quiz/lesson/course progress atomically.
 *
 * @param {string} uid - Verified student UID.
 * @param {unknown} input - Raw request body.
 * @return {Promise<AssessmentResult<FinishQuizView>>} Result.
 */
export async function finishQuiz(
  uid: string,
  input: unknown
): Promise<AssessmentResult<FinishQuizView>> {
  const request = validateFinishInput(input);
  if (!request) {
    return {ok: false, code: "INVALID_REQUEST"};
  }
  const db = getFirestore();
  const operation = "finishQuiz";
  const hash = requestHash(request);
  try {
    const data = await db.runTransaction(async (transaction) => {
      const nowMs = Date.now();
      await requireActiveStudent(transaction, db, uid);
      const idempotency = await checkIdempotency(
        transaction,
        db,
        uid,
        operation,
        request.idempotencyKey,
        hash,
        nowMs
      );
      if (idempotency.replay !== undefined) {
        return idempotency.replay as FinishQuizView;
      }
      const reference = attemptRef(db, uid, request.attemptId);
      const attemptSnap = await transaction.get(reference);
      if (!attemptSnap.exists) {
        throw new AssessmentError("NOT_FOUND");
      }
      const attempt = attemptSnap.data() ?? {};
      if (attempt.uid !== uid) {
        throw new AssessmentError("FORBIDDEN");
      }
      if (attempt.status === "void") {
        throw new AssessmentError("STATE_CONFLICT");
      }
      if (attempt.status === "finalized" || attempt.status === "expired") {
        const response = finishResponseFromAttempt(attempt, reference.id);
        writeIdempotency(
          transaction,
          idempotency.ref,
          operation,
          hash,
          response,
          nowMs
        );
        return response;
      }
      if (attempt.status !== "active") {
        throw new AssessmentError("STATE_CONFLICT");
      }
      const quizId = String(attempt.quizId ?? "");
      if (quizId.length === 0) {
        throw new AssessmentError("SERVICE_UNAVAILABLE");
      }
      const stateRef = quizStateRef(db, uid, quizId);
      const stateSnap = await transaction.get(stateRef);
      const stateData = stateSnap.exists ?
        stateSnap.data() ?? null :
        null;
      const loaded = await loadTerminalContext(
        transaction,
        db,
        uid,
        attempt
      );
      const deadlineMs = toMillis(attempt.deadlineAt);
      if (deadlineMs === null) {
        throw new AssessmentError("SERVICE_UNAVAILABLE");
      }
      const status = nowMs >= deadlineMs ? "expired" : "finalized";
      const grade = gradeAttempt(
        attempt,
        loaded.questions,
        nowMs,
        status
      );
      const response = applyTerminalWrites(
        transaction,
        db,
        uid,
        reference,
        attempt,
        stateRef,
        stateData,
        grade,
        loaded,
        nowMs,
        {finalizeKey: request.idempotencyKey}
      );
      writeIdempotency(
        transaction,
        idempotency.ref,
        operation,
        hash,
        response,
        nowMs
      );
      return response;
    });
    return {ok: true, data};
  } catch (error) {
    return toFailure(error);
  }
}

// -------------------------------------------
// getStudentProgress
// -------------------------------------------

/**
 * Maps stored course-progress documents onto the public projection.
 *
 * @param {DocumentData[]} documents - Stored course docs.
 * @return {CourseProgressView[]} Sorted projection.
 */
function mapCourseProgress(
  documents: DocumentData[]
): CourseProgressView[] {
  const courses: CourseProgressView[] = documents.map((data) => {
    const rawStatus = data.status;
    const status = rawStatus === "locked" ||
      rawStatus === "unlocked" ||
      rawStatus === "inProgress" ||
      rawStatus === "completed" ?
      rawStatus :
      "locked";
    const rawSource = data.unlockSource;
    const unlockSource = rawSource === "default" ||
      rawSource === "finalPass" ||
      rawSource === "admin" ?
      rawSource :
      null;
    const courseId = typeof data.courseId === "string" ?
      data.courseId :
      "";
    return {
      courseId,
      order: Number.isInteger(data.order) ?
        data.order as number :
        Math.max(1, courseNumber(courseId)),
      status,
      unlockedAt: toIso(data.unlockedAt),
      unlockSource,
      completedAt: toIso(data.completedAt),
      finalPassedAt: toIso(data.finalPassedAt),
      finalBestScore: Number.isInteger(data.finalBestScore) ?
        data.finalBestScore as number :
        null,
      finalBestTotal: Number.isInteger(data.finalBestTotal) ?
        data.finalBestTotal as number :
        20,
      contentVersion: typeof data.contentVersion === "string" ?
        data.contentVersion :
        "",
      updatedAt: toIsoRequired(data.updatedAt),
    };
  });
  courses.sort((left, right) =>
    left.order - right.order ||
    left.courseId.localeCompare(right.courseId)
  );
  return courses;
}

/**
 * Maps stored lesson-progress documents onto the public projection.
 *
 * @param {DocumentData[]} documents - Stored lesson docs.
 * @param {string[]} ids - Matching document IDs.
 * @return {LessonProgressView[]} Sorted projection.
 */
function mapLessonProgress(
  documents: DocumentData[],
  ids: string[]
): LessonProgressView[] {
  const lessons: LessonProgressView[] = documents.map((data, index) => {
    const id = ids[index] ?? "";
    return {
      lessonId: typeof data.lessonId === "string" ? data.lessonId : id,
      courseId: typeof data.courseId === "string" ?
        data.courseId :
        (/^lesson-\d{2}-\d{2}$/.test(id) ?
          `course-${id.slice("lesson-".length, "lesson-".length + 2)}` :
          ""),
      lessonOrder: Number.isInteger(data.lessonOrder) ?
        data.lessonOrder as number :
        lessonOrderFromId(id),
      checkpointPassed: Boolean(data.checkpointPassed),
      checkpointPassedAt: toIso(data.checkpointPassedAt),
      checkpointContentVersion:
        typeof data.checkpointContentVersion === "string" ?
          data.checkpointContentVersion :
          null,
      isCompleted: Boolean(data.isCompleted),
      completedAt: toIso(data.completedAt),
      lessonQuizPassed: Boolean(data.lessonQuizPassed),
      lessonQuizBestScore: Number.isInteger(data.lessonQuizBestScore) ?
        data.lessonQuizBestScore as number :
        null,
      lastAttemptId: typeof data.lastAttemptId === "string" ?
        data.lastAttemptId :
        null,
      contentVersion: typeof data.contentVersion === "string" ?
        data.contentVersion :
        "",
      updatedAt: toIsoRequired(data.updatedAt),
    };
  });
  lessons.sort((left, right) =>
    left.courseId.localeCompare(right.courseId) ||
    left.lessonOrder - right.lessonOrder ||
    left.lessonId.localeCompare(right.lessonId)
  );
  return lessons;
}

/**
 * Maps stored quiz-state documents onto the public projection.
 *
 * @param {DocumentData[]} documents - Stored quiz-state docs.
 * @param {string[]} ids - Matching document IDs.
 * @return {QuizProgressView[]} Sorted projection.
 */
function mapQuizProgress(
  documents: DocumentData[],
  ids: string[]
): QuizProgressView[] {
  const quizzes: QuizProgressView[] = documents.map((data, index) => {
    const id = ids[index] ?? "";
    const cycleNumber = Number.isInteger(data.cycleNumber) &&
      (data.cycleNumber as number) >= 1 ?
      data.cycleNumber as number :
      1;
    const attemptsUsed = Number.isInteger(data.cycleAttemptsUsed) ?
      Math.min(Math.max(data.cycleAttemptsUsed as number, 0), 3) :
      0;
    return {
      quizId: typeof data.quizId === "string" ? data.quizId : id,
      cycleNumber,
      cycleAttemptsUsed: attemptsUsed,
      cooldownUntil: toIso(data.cooldownUntil),
      bestCorrectCount: Number.isInteger(data.bestCorrectCount) ?
        data.bestCorrectCount as number :
        null,
      bestScorePercent: Number.isInteger(data.bestScorePercent) ?
        data.bestScorePercent as number :
        null,
      totalAttempts: Number.isInteger(data.totalAttempts) &&
        (data.totalAttempts as number) >= 0 ?
        data.totalAttempts as number :
        0,
      passedAt: toIso(data.passedAt),
      updatedAt: toIsoRequired(data.updatedAt),
    };
  });
  quizzes.sort((left, right) => left.quizId.localeCompare(right.quizId));
  return quizzes;
}

/**
 * Returns the authenticated student's course, lesson, and quiz
 * progress projection.
 *
 * @param {string} uid - Verified student UID.
 * @return {Promise<AssessmentResult<StudentProgressView>>} Result.
 */
export async function getStudentProgress(
  uid: string
): Promise<AssessmentResult<StudentProgressView>> {
  const db = getFirestore();
  try {
    const data = await db.runTransaction(async (transaction) => {
      await requireActiveStudent(transaction, db, uid);
      const userRef = db.collection("users").doc(uid);
      const coursesSnap = await transaction.get(
        userRef.collection("courseProgress")
      );
      const lessonsSnap = await transaction.get(
        userRef.collection("lessonProgress")
      );
      const quizzesSnap = await transaction.get(
        userRef.collection("quizState")
      );
      return {
        courses: mapCourseProgress(
          coursesSnap.docs.map((document) => document.data())
        ),
        lessons: mapLessonProgress(
          lessonsSnap.docs.map((document) => document.data()),
          lessonsSnap.docs.map((document) => document.id)
        ),
        quizzes: mapQuizProgress(
          quizzesSnap.docs.map((document) => document.data()),
          quizzesSnap.docs.map((document) => document.id)
        ),
      };
    });
    return {ok: true, data};
  } catch (error) {
    return toFailure(error);
  }
}
