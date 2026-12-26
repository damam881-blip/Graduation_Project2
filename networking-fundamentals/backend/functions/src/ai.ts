/**
 * N5-05 - trusted backend proxy for the local AI tutor service.
 *
 * The Flutter client never calls the FastAPI service directly. This module
 * validates the student request, enforces a per-user rate limit, rejects calls
 * while a quiz attempt is active, verifies the course/lesson belongs to the
 * active published content version and the student may access it, then calls
 * the internal FastAPI service with the shared internal token. Any timeout,
 * outage, or malformed service response degrades to SERVICE_UNAVAILABLE.
 */

import {getFirestore} from "firebase-admin/firestore";
import type {Firestore} from "firebase-admin/firestore";
import type {ApiErrorCode} from "./api-errors";

export type AiLanguage = "en" | "ar";
export type AiMode = "general" | "course";

export type AiHistoryMessage = {
  role: "user" | "assistant";
  content: string;
};

export type AiChatRequest = {
  question: string;
  language: AiLanguage;
  mode: AiMode;
  courseId?: string;
  lessonId?: string;
  contentVersion?: string;
  history: AiHistoryMessage[];
  sessionId?: string;
};

export type AiCitation = {
  sourceId: string;
  courseId?: string;
  lessonId?: string;
  sectionId?: string;
  lessonTitle?: string;
  courseTitle?: string;
  sourceType?: string;
  title?: string;
  snippet?: string;
  score?: number;
};

export type AiChatView = {
  answer: string;
  language: AiLanguage;
  mode: AiMode;
  contentVersion: string;
  grounded: boolean;
  citations: AiCitation[];
  model: string;
  sessionId?: string;
  messageId?: string;
  warning?: string;
};

export type AiErrorDetails = {
  reason?: string;
  currentContentVersion?: string;
};

export type AiResult<T> =
  | {ok: true; data: T}
  | {ok: false; code: ApiErrorCode; details?: AiErrorDetails};

export type AiRateLimiter = {
  allow(uid: string, nowMs: number): boolean;
};

export type AiServicePayload = AiChatRequest & {
  contentVersion: string;
  userUid?: string;
};

export type AiDependencies = {
  serviceUrl?: string;
  internalToken?: string;
  timeoutMs?: number;
  now?: () => number;
  rateLimiter?: AiRateLimiter;
  readActiveVersion?: () => Promise<string | null>;
  hasActiveQuiz?: (uid: string, nowMs: number) => Promise<boolean>;
  isCourseAllowed?: (
    uid: string,
    version: string,
    courseId: string,
    lessonId: string | null
  ) => Promise<boolean>;
  callService?: (
    payload: AiServicePayload
  ) => Promise<{ok: true; data: AiChatView} | {ok: false; code: ApiErrorCode}>;
};

const DEFAULT_SERVICE_URL = "http://127.0.0.1:8090";
const DEFAULT_INTERNAL_TOKEN = "local-dev-internal-token";
const DEFAULT_TIMEOUT_MS = (() => {
  const raw = process.env.AI_TIMEOUT_MS;
  const parsed = raw ? Number(raw) : NaN;
  return Number.isFinite(parsed) && parsed > 0 ? parsed : 45000;
})();
const DEFAULT_RATE_LIMIT = 20;
const RATE_WINDOW_MS = 60 * 1000;
const MAX_QUESTION_CHARS = 1000;
const MAX_HISTORY = 10;
const MAX_HISTORY_MESSAGE_CHARS = 2000;
const COURSE_PATTERN = /^course-\d{2}$/;
const LESSON_PATTERN = /^lesson-\d{2}-\d{2}$/;
const VERSION_PATTERN = /^v\d{3}$/;

/**
 * Creates an in-memory sliding-window rate limiter keyed by UID.
 *
 * Emulator/function instances are single-process for the local demo; this is
 * a resource budget, not a cross-instance quota.
 *
 * @param {number} limit - Maximum requests per window per UID.
 * @param {number} windowMs - Window length in milliseconds.
 * @return {AiRateLimiter} Limiter.
 */
export function createRateLimiter(
  limit: number,
  windowMs: number
): AiRateLimiter {
  const hits = new Map<string, number[]>();
  return {
    allow(uid: string, nowMs: number): boolean {
      const recent = (hits.get(uid) ?? []).filter(
        (timestamp) => nowMs - timestamp < windowMs
      );
      if (recent.length >= limit) {
        hits.set(uid, recent);
        return false;
      }
      recent.push(nowMs);
      hits.set(uid, recent);
      return true;
    },
  };
}

const defaultRateLimiter = createRateLimiter(
  Number(process.env.AI_RATE_LIMIT_PER_MINUTE) || DEFAULT_RATE_LIMIT,
  RATE_WINDOW_MS
);

/**
 * Checks whether a value is a plain object.
 *
 * @param {unknown} value - Candidate value.
 * @return {boolean} True for non-array objects.
 */
function isPlainObject(value: unknown): value is Record<string, unknown> {
  return typeof value === "object" && value !== null && !Array.isArray(value);
}

/**
 * Validates and normalizes an untrusted request body.
 *
 * @param {unknown} raw - Request body.
 * @return {object} Parsed request or INVALID_REQUEST failure.
 */
export function parseAiRequest(
  raw: unknown
):
  | {ok: true; request: AiChatRequest}
  | {ok: false; code: ApiErrorCode; details?: AiErrorDetails} {
  if (!isPlainObject(raw)) {
    return {ok: false, code: "INVALID_REQUEST"};
  }

  if (typeof raw.question !== "string") {
    return {ok: false, code: "INVALID_REQUEST"};
  }
  const question = raw.question.trim();
  if (question.length < 1 || question.length > MAX_QUESTION_CHARS) {
    return {ok: false, code: "INVALID_REQUEST"};
  }

  const language = raw.language === undefined ? "en" : raw.language;
  if (language !== "en" && language !== "ar") {
    return {ok: false, code: "INVALID_REQUEST"};
  }

  const mode = raw.mode === undefined ? "general" : raw.mode;
  if (mode !== "general" && mode !== "course") {
    return {ok: false, code: "INVALID_REQUEST"};
  }

  let courseId: string | undefined;
  if (raw.courseId !== undefined) {
    if (
      typeof raw.courseId !== "string" ||
      !COURSE_PATTERN.test(raw.courseId)
    ) {
      return {ok: false, code: "INVALID_REQUEST"};
    }
    courseId = raw.courseId;
  }

  let lessonId: string | undefined;
  if (raw.lessonId !== undefined) {
    if (
      typeof raw.lessonId !== "string" ||
      !LESSON_PATTERN.test(raw.lessonId)
    ) {
      return {ok: false, code: "INVALID_REQUEST"};
    }
    lessonId = raw.lessonId;
  }

  if (mode === "course" && courseId === undefined) {
    return {ok: false, code: "INVALID_REQUEST"};
  }
  if (lessonId !== undefined && courseId === undefined) {
    return {ok: false, code: "INVALID_REQUEST"};
  }

  let contentVersion: string | undefined;
  if (raw.contentVersion !== undefined) {
    if (
      typeof raw.contentVersion !== "string" ||
      !VERSION_PATTERN.test(raw.contentVersion)
    ) {
      return {ok: false, code: "INVALID_REQUEST"};
    }
    contentVersion = raw.contentVersion;
  }

  let sessionId: string | undefined;
  if (raw.sessionId !== undefined) {
    if (
      typeof raw.sessionId !== "string" ||
      raw.sessionId.length < 1 ||
      raw.sessionId.length > 128
    ) {
      return {ok: false, code: "INVALID_REQUEST"};
    }
    sessionId = raw.sessionId;
  }

  const history: AiHistoryMessage[] = [];
  if (raw.history !== undefined) {
    if (!Array.isArray(raw.history)) {
      return {ok: false, code: "INVALID_REQUEST"};
    }
    if (raw.history.length > MAX_HISTORY) {
      return {ok: false, code: "INVALID_REQUEST"};
    }
    for (const item of raw.history) {
      if (!isPlainObject(item)) {
        return {ok: false, code: "INVALID_REQUEST"};
      }
      const role = item.role;
      const content = item.content;
      if (
        (role !== "user" && role !== "assistant") ||
        typeof content !== "string" ||
        content.length < 1 ||
        content.length > MAX_HISTORY_MESSAGE_CHARS
      ) {
        return {ok: false, code: "INVALID_REQUEST"};
      }
      history.push({role, content});
    }
  }

  const request: AiChatRequest = {
    question,
    language,
    mode,
    history,
  };
  if (courseId !== undefined) request.courseId = courseId;
  if (lessonId !== undefined) request.lessonId = lessonId;
  if (contentVersion !== undefined) request.contentVersion = contentVersion;
  if (sessionId !== undefined) request.sessionId = sessionId;
  return {ok: true, request};
}

/**
 * Reads the active content pointer.
 *
 * @param {Firestore} db - Firestore instance.
 * @return {Promise<string | null>} Active version or null.
 */
async function readActiveVersionDefault(db: Firestore): Promise<string | null> {
  const snapshot = await db.doc("system/publishedContentVersion").get();
  const version = snapshot.exists ? snapshot.data()?.contentVersion : null;
  return typeof version === "string" && version.length > 0 ? version : null;
}

/**
 * Converts a Firestore/Date/string deadline to epoch milliseconds.
 *
 * @param {unknown} value - Stored deadline.
 * @return {number | null} Epoch milliseconds or null when unreadable.
 */
function deadlineMillis(value: unknown): number | null {
  if (typeof value === "object" && value !== null && "toMillis" in value) {
    const toMillis = (value as {toMillis?: unknown}).toMillis;
    if (typeof toMillis === "function") {
      const millis = (toMillis as () => number).call(value);
      return Number.isFinite(millis) ? millis : null;
    }
  }
  if (value instanceof Date) {
    return value.getTime();
  }
  if (typeof value === "string") {
    const parsed = Date.parse(value);
    return Number.isNaN(parsed) ? null : parsed;
  }
  return null;
}

/**
 * Checks for any live active quiz attempt for the student.
 *
 * @param {Firestore} db - Firestore instance.
 * @param {string} uid - Student UID.
 * @param {number} nowMs - Current server time.
 * @return {Promise<boolean>} True while an unexpired attempt is active.
 */
async function hasActiveQuizDefault(
  db: Firestore,
  uid: string,
  nowMs: number
): Promise<boolean> {
  const snapshot = await db
    .collection("users")
    .doc(uid)
    .collection("quizState")
    .get();

  return snapshot.docs.some((document) => {
    const data = document.data();
    if (
      typeof data.activeAttemptId !== "string" ||
      data.activeAttemptId.length === 0
    ) {
      return false;
    }
    const deadline = deadlineMillis(data.activeDeadlineAt);
    // A missing/unreadable deadline is treated conservatively as blocking.
    return deadline === null || deadline > nowMs;
  });
}

/**
 * Checks the course/lesson exists in the active version and is unlocked for
 * the student (course-01 is the default unlocked course).
 *
 * @param {Firestore} db - Firestore instance.
 * @param {string} uid - Student UID.
 * @param {string} version - Active content version.
 * @param {string} courseId - Requested course.
 * @param {string | null} lessonId - Requested lesson, if any.
 * @return {Promise<boolean>} True when the course/lesson is allowed.
 */
async function isCourseAllowedDefault(
  db: Firestore,
  uid: string,
  version: string,
  courseId: string,
  lessonId: string | null
): Promise<boolean> {
  if (courseId !== "course-01") {
    const progress = await db
      .doc(`users/${uid}/courseProgress/${courseId}`)
      .get();
    const status = progress.exists ? progress.data()?.status : null;
    if (typeof status !== "string" || status === "locked") {
      return false;
    }
  }

  const course = await db
    .doc(`contentVersions/${version}/courses/${courseId}`)
    .get();
  if (!course.exists) {
    return false;
  }

  if (lessonId === null) {
    return true;
  }

  const lesson = await db
    .doc(
      `contentVersions/${version}/courses/${courseId}/lessons/${lessonId}`
    )
    .get();
  return lesson.exists && lesson.data()?.courseId === courseId;
}

/**
 * Validates the FastAPI response shape before returning it to the client.
 *
 * @param {unknown} raw - Parsed JSON body.
 * @return {AiChatView | null} Validated view or null.
 */
function parseServiceResponse(raw: unknown): AiChatView | null {
  if (!isPlainObject(raw)) return null;
  const asString = (v: unknown): string | undefined =>
    typeof v === "string" ? v : undefined;
  const asNumber = (v: unknown): number | undefined =>
    typeof v === "number" && Number.isFinite(v) ? v : undefined;
  const {
    answer,
    language,
    mode,
    contentVersion,
    grounded,
    citations,
    model,
    sessionId,
    messageId,
    warning,
  } = raw;
  if (
    typeof answer !== "string" ||
    (language !== "en" && language !== "ar") ||
    (mode !== "general" && mode !== "course") ||
    typeof contentVersion !== "string" ||
    typeof grounded !== "boolean" ||
    typeof model !== "string" ||
    !Array.isArray(citations)
  ) {
    return null;
  }

  const parsedCitations: AiCitation[] = [];
  for (const citation of citations) {
    if (!isPlainObject(citation)) return null;
    if (typeof citation.sourceId !== "string") return null;
    parsedCitations.push({
      sourceId: citation.sourceId as string,
      courseId: asString(citation.courseId),
      lessonId: asString(citation.lessonId),
      sectionId: asString(citation.sectionId),
      lessonTitle: asString(citation.lessonTitle),
      courseTitle: asString(citation.courseTitle),
      sourceType: asString(citation.sourceType),
      title: asString(citation.title),
      snippet: asString(citation.snippet),
      score: asNumber(citation.score),
    });
  }

  return {
    answer,
    language,
    mode,
    contentVersion,
    grounded,
    citations: parsedCitations,
    model,
    sessionId: asString(sessionId),
    messageId: asString(messageId),
    warning: asString(warning),
  };
}

/**
 * Calls the internal FastAPI service with a timeout.
 *
 * @param {AiServicePayload} payload - Validated payload.
 * @param {object} config - Service URL, token, timeout.
 * @return {Promise<object>} Validated response or SERVICE_UNAVAILABLE.
 */
async function callServiceDefault(
  payload: AiServicePayload,
  config: {serviceUrl: string; internalToken: string; timeoutMs: number}
): Promise<{ok: true; data: AiChatView} | {ok: false; code: ApiErrorCode}> {
  const controller = new AbortController();
  const timer = setTimeout(() => controller.abort(), config.timeoutMs);
  try {
    const url = `${config.serviceUrl.replace(/\/+$/, "")}/v1/chat`;
    const response = await fetch(url, {
      method: "POST",
      headers: {
        "Content-Type": "application/json",
        "X-Internal-Token": config.internalToken,
      },
      body: JSON.stringify(payload),
      signal: controller.signal,
    });
    if (response.status !== 200) {
      return {ok: false, code: "SERVICE_UNAVAILABLE"};
    }
    const parsed = parseServiceResponse(await response.json());
    if (parsed === null) {
      return {ok: false, code: "SERVICE_UNAVAILABLE"};
    }
    return {ok: true, data: parsed};
  } catch {
    return {ok: false, code: "SERVICE_UNAVAILABLE"};
  } finally {
    clearTimeout(timer);
  }
}

/**
 * Runs the trusted AI proxy for an authenticated student.
 *
 * @param {string} uid - Verified student UID.
 * @param {unknown} rawBody - Untrusted request body.
 * @param {AiDependencies} [deps] - Injectable test seams.
 * @return {Promise<AiResult<AiChatView>>} Grounded answer or API error.
 */
export async function invokeAi(
  uid: string,
  rawBody: unknown,
  deps: AiDependencies = {}
): Promise<AiResult<AiChatView>> {
  const parsed = parseAiRequest(rawBody);
  if (!parsed.ok) {
    return parsed;
  }
  const request = parsed.request;
  let db: Firestore | null = null;
  const getDb = (): Firestore => {
    db ??= getFirestore();
    return db;
  };
  const now = deps.now ?? (() => Date.now());
  const nowMs = now();

  const limiter = deps.rateLimiter ?? defaultRateLimiter;
  if (!limiter.allow(uid, nowMs)) {
    return {
      ok: false,
      code: "SERVICE_UNAVAILABLE",
      details: {reason: "RATE_LIMITED"},
    };
  }

  const readActiveVersion =
    deps.readActiveVersion ?? (() => readActiveVersionDefault(getDb()));
  const hasActiveQuiz =
    deps.hasActiveQuiz ?? ((id, at) => hasActiveQuizDefault(getDb(), id, at));
  const isCourseAllowed =
    deps.isCourseAllowed ??
    ((id, version, course, lesson) =>
      isCourseAllowedDefault(getDb(), id, version, course, lesson));
  const config = {
    serviceUrl:
      deps.serviceUrl ?? process.env.AI_SERVICE_URL ?? DEFAULT_SERVICE_URL,
    internalToken:
      deps.internalToken ??
      process.env.AI_INTERNAL_TOKEN ??
      DEFAULT_INTERNAL_TOKEN,
    timeoutMs: deps.timeoutMs ?? DEFAULT_TIMEOUT_MS,
  };
  const callService =
    deps.callService ??
    ((payload: AiServicePayload) => callServiceDefault(payload, config));

  let activeVersion: string | null;
  try {
    activeVersion = await readActiveVersion();
  } catch {
    return {ok: false, code: "SERVICE_UNAVAILABLE"};
  }
  if (activeVersion === null) {
    return {ok: false, code: "SERVICE_UNAVAILABLE"};
  }
  if (
    request.contentVersion !== undefined &&
    request.contentVersion !== activeVersion
  ) {
    return {
      ok: false,
      code: "STATE_CONFLICT",
      details: {
        reason: "CONTENT_VERSION_MISMATCH",
        currentContentVersion: activeVersion,
      },
    };
  }

  try {
    if (await hasActiveQuiz(uid, nowMs)) {
      return {
        ok: false,
        code: "STATE_CONFLICT",
        details: {reason: "ACTIVE_QUIZ"},
      };
    }
  } catch {
    return {ok: false, code: "SERVICE_UNAVAILABLE"};
  }

  if (request.mode === "course") {
    try {
      const allowed = await isCourseAllowed(
        uid,
        activeVersion,
        request.courseId as string,
        request.lessonId ?? null
      );
      if (!allowed) {
        return {
          ok: false,
          code: "FORBIDDEN",
          details: {reason: "COURSE_NOT_ALLOWED"},
        };
      }
    } catch {
      return {ok: false, code: "SERVICE_UNAVAILABLE"};
    }
  }

  const payload: AiServicePayload = {
    ...request,
    contentVersion: activeVersion,
    userUid: uid,
  };
  if (request.mode === "general") {
    delete payload.courseId;
    delete payload.lessonId;
  }

  let result: {ok: true; data: AiChatView} | {ok: false; code: ApiErrorCode};
  try {
    result = await callService(payload);
  } catch {
    return {ok: false, code: "SERVICE_UNAVAILABLE"};
  }
  if (!result.ok) {
    return {ok: false, code: result.code};
  }
  if (result.data.contentVersion !== activeVersion) {
    return {ok: false, code: "SERVICE_UNAVAILABLE"};
  }
  return {ok: true, data: result.data};
}

export type AiSessionView = {
  id: string;
  user_uid?: string;
  title: string;
  created_at: string;
  updated_at: string;
  last_message_at?: string | null;
  message_count: number;
};

export type AiMessageView = {
  id: string;
  session_id: string;
  role: "user" | "assistant" | "system";
  content: string;
  created_at: string;
  model?: string | null;
  grounded?: boolean | null;
  language?: string | null;
  sources?: AiCitation[];
};

type AiSessionListResult =
  | {ok: true; data: {sessions: AiSessionView[]}}
  | {ok: false; code: ApiErrorCode};
type AiSessionResult =
  | {ok: true; data: {session: AiSessionView; messages?: AiMessageView[]}}
  | {ok: false; code: ApiErrorCode};
type AiDeleteResult =
  | {ok: true; data: {deleted: boolean; sessionId: string}}
  | {ok: false; code: ApiErrorCode};

/**
 * Resolves AI service config for session proxy calls.
 *
 * @param {AiDependencies} deps - Optional overrides.
 * @return {object} Service config.
 */
function aiConfig(deps: AiDependencies): {
  serviceUrl: string;
  internalToken: string;
  timeoutMs: number;
} {
  return {
    serviceUrl:
      deps.serviceUrl ?? process.env.AI_SERVICE_URL ?? DEFAULT_SERVICE_URL,
    internalToken:
      deps.internalToken ??
      process.env.AI_INTERNAL_TOKEN ??
      DEFAULT_INTERNAL_TOKEN,
    timeoutMs: deps.timeoutMs ?? DEFAULT_TIMEOUT_MS,
  };
}

/**
 * Calls the internal AI service and returns parsed JSON.
 *
 * @param {string} path - Service path.
 * @param {object} init - Request init.
 * @param {object} config - Service config.
 * @return {Promise<object>} Result.
 */
async function callServiceJson<T>(
  path: string,
  init: {method: string; body?: unknown; query?: Record<string, string>},
  config: {serviceUrl: string; internalToken: string; timeoutMs: number}
): Promise<{ok: true; data: T} | {ok: false; code: ApiErrorCode}> {
  const controller = new AbortController();
  const timeout = setTimeout(() => controller.abort(), config.timeoutMs);
  try {
    const url = new URL(path, config.serviceUrl);
    if (init.query) {
      for (const [key, value] of Object.entries(init.query)) {
        url.searchParams.set(key, value);
      }
    }
    const response = await fetch(url, {
      method: init.method,
      headers: {
        "Content-Type": "application/json",
        "X-Internal-Token": config.internalToken,
      },
      body: init.body === undefined ? undefined : JSON.stringify(init.body),
      signal: controller.signal,
    });
    const raw = await response.json().catch(() => null);
    if (!response.ok) {
      if (response.status === 404) {
        return {ok: false, code: "NOT_FOUND"};
      }
      return {ok: false, code: "SERVICE_UNAVAILABLE"};
    }
    return {ok: true, data: raw as T};
  } catch {
    return {ok: false, code: "SERVICE_UNAVAILABLE"};
  } finally {
    clearTimeout(timeout);
  }
}

/**
 * Creates an AI chat session for the authenticated user.
 *
 * @param {string} uid - Authenticated user id.
 * @param {unknown} raw - Request body.
 * @param {AiDependencies} deps - Optional overrides.
 * @return {Promise<AiSessionResult>} Result.
 */
export async function createAiSession(
  uid: string,
  raw: unknown,
  deps: AiDependencies = {}
): Promise<AiSessionResult> {
  const title =
    isPlainObject(raw) && typeof raw.title === "string" ?
      raw.title.slice(0, 120) :
      undefined;
  const result = await callServiceJson<{session: AiSessionView}>(
    "/v1/sessions",
    {method: "POST", body: {userUid: uid, title}},
    aiConfig(deps)
  );
  if (!result.ok) return result;
  if (!result.data || !isPlainObject(result.data.session)) {
    return {ok: false, code: "SERVICE_UNAVAILABLE"};
  }
  return {ok: true, data: {session: result.data.session}};
}

/**
 * Lists AI chat sessions for the authenticated user.
 *
 * @param {string} uid - Authenticated user id.
 * @param {AiDependencies} deps - Optional overrides.
 * @return {Promise<AiSessionListResult>} Result.
 */
export async function listAiSessions(
  uid: string,
  deps: AiDependencies = {}
): Promise<AiSessionListResult> {
  const result = await callServiceJson<{sessions: AiSessionView[]}>(
    "/v1/sessions",
    {method: "GET", query: {userUid: uid}},
    aiConfig(deps)
  );
  if (!result.ok) return result;
  const sessions = Array.isArray(result.data?.sessions) ?
    result.data.sessions :
    [];
  return {ok: true, data: {sessions}};
}

/**
 * Gets one AI chat session and its messages.
 *
 * @param {string} uid - Authenticated user id.
 * @param {unknown} raw - Request payload containing sessionId.
 * @param {AiDependencies} deps - Optional overrides.
 * @return {Promise<AiSessionResult>} Result.
 */
export async function getAiSession(
  uid: string,
  raw: unknown,
  deps: AiDependencies = {}
): Promise<AiSessionResult> {
  const sessionId = isPlainObject(raw) ? raw.sessionId : undefined;
  if (typeof sessionId !== "string" || !sessionId) {
    return {ok: false, code: "INVALID_REQUEST"};
  }
  const result = await callServiceJson<{
    session: AiSessionView;
    messages: AiMessageView[];
  }>(
    `/v1/sessions/${encodeURIComponent(sessionId)}`,
    {method: "GET", query: {userUid: uid}},
    aiConfig(deps)
  );
  if (!result.ok) return result;
  if (!result.data || !isPlainObject(result.data.session)) {
    return {ok: false, code: "SERVICE_UNAVAILABLE"};
  }
  return {
    ok: true,
    data: {
      session: result.data.session,
      messages: Array.isArray(result.data.messages) ? result.data.messages : [],
    },
  };
}

/**
 * Deletes an AI chat session for the authenticated user.
 *
 * @param {string} uid - Authenticated user id.
 * @param {unknown} raw - Request payload containing sessionId.
 * @param {AiDependencies} deps - Optional overrides.
 * @return {Promise<AiDeleteResult>} Result.
 */
export async function deleteAiSession(
  uid: string,
  raw: unknown,
  deps: AiDependencies = {}
): Promise<AiDeleteResult> {
  const sessionId = isPlainObject(raw) ? raw.sessionId : undefined;
  if (typeof sessionId !== "string" || !sessionId) {
    return {ok: false, code: "INVALID_REQUEST"};
  }
  const result = await callServiceJson<{
    deleted: boolean;
    sessionId: string;
  }>(
    `/v1/sessions/${encodeURIComponent(sessionId)}`,
    {method: "DELETE", query: {userUid: uid}},
    aiConfig(deps)
  );
  if (!result.ok) return result;
  return {
    ok: true,
    data: {
      deleted: Boolean(result.data?.deleted),
      sessionId,
    },
  };
}
