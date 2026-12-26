import {setGlobalOptions} from "firebase-functions/v2";
import {onRequest} from "firebase-functions/v2/https";
import type {Response} from "firebase-functions/v2/https";
import {successResponse, errorResponse} from "./api-response";
import {apiError} from "./api-errors";
import type {ApiErrorCode} from "./api-errors";
import {authenticate} from "./auth";
import {authorize} from "./authorization";
import {ensureProfile} from "./profile";
import {deleteAccountForUser} from "./delete-account";
import {
  submitCheckpointAnswer as submitCheckpointAnswerService,
  startQuiz as startQuizService,
  getQuizStatus as getQuizStatusService,
  saveQuizAnswer as saveQuizAnswerService,
  finishQuiz as finishQuizService,
  getStudentProgress as getStudentProgressService,
} from "./assessment";
import {
  invokeAi as invokeAiService,
  createAiSession as createAiSessionService,
  listAiSessions as listAiSessionsService,
  getAiSession as getAiSessionService,
  deleteAiSession as deleteAiSessionService,
} from "./ai";

setGlobalOptions({maxInstances: 10});

/**
 * Writes a standardized API error response.
 *
 * @param {Response} response - HTTP response.
 * @param {ApiErrorCode} code - Stable error identifier.
 * @param {unknown} [details] - Optional conflict metadata.
 * @return {void} Nothing.
 */
function sendApiError(
  response: Response,
  code: ApiErrorCode,
  details?: unknown
): void {
  const definition = apiError(code);

  response.status(definition.status).json(
    details === undefined ?
      errorResponse(code, definition.message) :
      errorResponse(code, definition.message, details)
  );
}

// -------------------------------------------
// Health Endpoint
// -------------------------------------------

export const health = onRequest((request, response) => {
  response.set("Cache-Control", "no-store");

  if (request.method !== "GET") {
    response.set("Allow", "GET");
    sendApiError(response, "METHOD_NOT_ALLOWED");
    return;
  }

  response.status(200).json(
    successResponse({
      status: "ok",
      service: "networking-backend",
    })
  );
});

// -------------------------------------------
// Authentication Endpoint
// -------------------------------------------

export const me = onRequest(async (request, response) => {
  response.set("Cache-Control", "no-store");

  if (request.method !== "GET") {
    response.set("Allow", "GET");
    sendApiError(response, "METHOD_NOT_ALLOWED");
    return;
  }

  const auth = await authenticate(request);

  if (!auth.ok) {
    sendApiError(response, auth.code);
    return;
  }

  response.status(200).json(
    successResponse({
      uid: auth.user.uid,
    })
  );
});

// -------------------------------------------
// Profile Provisioning Endpoint
// -------------------------------------------

export const profile = onRequest(async (request, response) => {
  response.set("Cache-Control", "no-store");

  if (request.method !== "POST") {
    response.set("Allow", "POST");
    sendApiError(response, "METHOD_NOT_SUPPORTED");
    return;
  }

  const auth = await authenticate(request);

  if (!auth.ok) {
    sendApiError(response, auth.code);
    return;
  }

  const result = await ensureProfile(auth.user);

  if (!result.ok) {
    sendApiError(response, result.code);
    return;
  }

  response.status(200).json(successResponse(result.profile));
});

// -------------------------------------------
// Account Deletion Endpoint
// -------------------------------------------

export const deleteAccount = onRequest(async (request, response) => {
  response.set("Cache-Control", "no-store");

  if (request.method !== "POST") {
    response.set("Allow", "POST");
    sendApiError(response, "METHOD_NOT_SUPPORTED");
    return;
  }

  const auth = await authenticate(request);

  if (!auth.ok) {
    sendApiError(response, auth.code);
    return;
  }

  const result = await deleteAccountForUser(auth.user.uid);

  if (!result.ok) {
    sendApiError(response, result.code);
    return;
  }

  response.status(200).json(
    successResponse({
      uid: result.uid,
      status: result.status,
    })
  );
});

// -------------------------------------------
// Student Authorization Endpoint
// -------------------------------------------

export const studentAccess = onRequest(async (request, response) => {
  response.set("Cache-Control", "no-store");

  if (request.method !== "GET") {
    response.set("Allow", "GET");
    sendApiError(response, "METHOD_NOT_ALLOWED");
    return;
  }

  const result = await authorize(request, "student");

  if (!result.ok) {
    sendApiError(response, result.code);
    return;
  }

  response.status(200).json(
    successResponse({
      uid: result.uid,
      role: result.role,
    })
  );
});

// -------------------------------------------
// Admin Authorization Endpoint
// -------------------------------------------

export const adminAccess = onRequest(async (request, response) => {
  response.set("Cache-Control", "no-store");

  if (request.method !== "GET") {
    response.set("Allow", "GET");
    sendApiError(response, "METHOD_NOT_ALLOWED");
    return;
  }

  const result = await authorize(request, "admin");

  if (!result.ok) {
    sendApiError(response, result.code);
    return;
  }

  response.status(200).json(
    successResponse({
      uid: result.uid,
      role: result.role,
    })
  );
});

// -------------------------------------------
// N4 Assessment Endpoints
// -------------------------------------------

export const submitCheckpointAnswer = onRequest(
  async (request, response) => {
    response.set("Cache-Control", "no-store");

    if (request.method !== "POST") {
      response.set("Allow", "POST");
      sendApiError(response, "METHOD_NOT_SUPPORTED");
      return;
    }

    const auth = await authorize(request, "student");
    if (!auth.ok) {
      sendApiError(response, auth.code);
      return;
    }

    const result = await submitCheckpointAnswerService(
      auth.uid,
      request.body
    );
    if (!result.ok) {
      sendApiError(response, result.code, result.details);
      return;
    }

    response.status(200).json(successResponse(result.data));
  }
);

export const startQuiz = onRequest(async (request, response) => {
  response.set("Cache-Control", "no-store");

  if (request.method !== "POST") {
    response.set("Allow", "POST");
    sendApiError(response, "METHOD_NOT_SUPPORTED");
    return;
  }

  const auth = await authorize(request, "student");
  if (!auth.ok) {
    sendApiError(response, auth.code);
    return;
  }

  const result = await startQuizService(auth.uid, request.body);
  if (!result.ok) {
    sendApiError(response, result.code, result.details);
    return;
  }

  response.status(200).json(successResponse(result.data));
});

export const getQuizStatus = onRequest(async (request, response) => {
  response.set("Cache-Control", "no-store");

  if (request.method !== "GET") {
    response.set("Allow", "GET");
    sendApiError(response, "METHOD_NOT_ALLOWED");
    return;
  }

  const auth = await authorize(request, "student");
  if (!auth.ok) {
    sendApiError(response, auth.code);
    return;
  }

  const result = await getQuizStatusService(auth.uid, request.query);
  if (!result.ok) {
    sendApiError(response, result.code, result.details);
    return;
  }

  response.status(200).json(successResponse(result.data));
});

export const saveQuizAnswer = onRequest(async (request, response) => {
  response.set("Cache-Control", "no-store");

  if (request.method !== "POST") {
    response.set("Allow", "POST");
    sendApiError(response, "METHOD_NOT_SUPPORTED");
    return;
  }

  const auth = await authorize(request, "student");
  if (!auth.ok) {
    sendApiError(response, auth.code);
    return;
  }

  const result = await saveQuizAnswerService(auth.uid, request.body);
  if (!result.ok) {
    sendApiError(response, result.code, result.details);
    return;
  }

  response.status(200).json(successResponse(result.data));
});

export const finishQuiz = onRequest(async (request, response) => {
  response.set("Cache-Control", "no-store");

  if (request.method !== "POST") {
    response.set("Allow", "POST");
    sendApiError(response, "METHOD_NOT_SUPPORTED");
    return;
  }

  const auth = await authorize(request, "student");
  if (!auth.ok) {
    sendApiError(response, auth.code);
    return;
  }

  const result = await finishQuizService(auth.uid, request.body);
  if (!result.ok) {
    sendApiError(response, result.code, result.details);
    return;
  }

  response.status(200).json(successResponse(result.data));
});

export const getStudentProgress = onRequest(async (request, response) => {
  response.set("Cache-Control", "no-store");

  if (request.method !== "GET") {
    response.set("Allow", "GET");
    sendApiError(response, "METHOD_NOT_ALLOWED");
    return;
  }

  const auth = await authorize(request, "student");
  if (!auth.ok) {
    sendApiError(response, auth.code);
    return;
  }

  const result = await getStudentProgressService(auth.uid);
  if (!result.ok) {
    sendApiError(response, result.code, result.details);
    return;
  }

  response.status(200).json(successResponse(result.data));
});

// -------------------------------------------
// N5 Trusted AI Tutor Proxy
// -------------------------------------------

export const invokeAi = onRequest(async (request, response) => {
  response.set("Cache-Control", "no-store");

  if (request.method !== "POST") {
    response.set("Allow", "POST");
    sendApiError(response, "METHOD_NOT_SUPPORTED");
    return;
  }

  const auth = await authorize(request, "student");
  if (!auth.ok) {
    sendApiError(response, auth.code);
    return;
  }

  const result = await invokeAiService(auth.uid, request.body);
  if (!result.ok) {
    sendApiError(response, result.code, result.details);
    return;
  }

  response.status(200).json(successResponse(result.data));
});

// AI Tutor conversation sessions (SQLite-backed, via Python service)
export const aiSessions = onRequest(async (request, response) => {
  response.set("Cache-Control", "no-store");

  const auth = await authorize(request, "student");
  if (!auth.ok) {
    sendApiError(response, auth.code);
    return;
  }

  if (request.method === "GET") {
    const sessionId =
      typeof request.query.sessionId === "string" ?
        request.query.sessionId :
        undefined;
    const result = sessionId ?
      await getAiSessionService(auth.uid, {sessionId}) :
      await listAiSessionsService(auth.uid);
    if (!result.ok) {
      sendApiError(response, result.code);
      return;
    }
    response.status(200).json(successResponse(result.data));
    return;
  }

  if (request.method === "POST") {
    const result = await createAiSessionService(auth.uid, request.body);
    if (!result.ok) {
      sendApiError(response, result.code);
      return;
    }
    response.status(200).json(successResponse(result.data));
    return;
  }

  if (request.method === "DELETE") {
    const body = request.body as Record<string, unknown> | undefined;
    const sessionId =
      typeof request.query.sessionId === "string" ?
        request.query.sessionId :
        (isPlainObject(body) && typeof body.sessionId === "string" ?
          body.sessionId :
          undefined);
    const result = await deleteAiSessionService(auth.uid, {sessionId});
    if (!result.ok) {
      sendApiError(response, result.code);
      return;
    }
    response.status(200).json(successResponse(result.data));
    return;
  }

  response.set("Allow", "GET, POST, DELETE");
  sendApiError(response, "METHOD_NOT_SUPPORTED");
});

/**
 * Narrow an unknown value to a plain object.
 *
 * @param {unknown} value - Value to test.
 * @return {boolean} True when value is a non-array object.
 */
function isPlainObject(value: unknown): value is Record<string, unknown> {
  return typeof value === "object" && value !== null && !Array.isArray(value);
}
