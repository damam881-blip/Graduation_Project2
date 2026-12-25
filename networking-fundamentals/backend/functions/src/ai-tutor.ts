import {onRequest} from "firebase-functions/v2/https";
import type {Response} from "firebase-functions/v2/https";

import {authorize} from "./authorization";
import {errorResponse, successResponse} from "./api-response";

type TutorInput = {
  language: "ar" | "en";
  question: string;
  contentVersion: string;
  courseId?: string;
  lessonId?: string;
};

/**
 * Checks whether a value is a non-null, non-array object.
 * @param {unknown} value - Value to inspect.
 * @return {boolean} Whether the value is a record.
 */
function isRecord(value: unknown): value is Record<string, unknown> {
  return typeof value === "object" && value !== null && !Array.isArray(value);
}

/**
 * Sends a standardized API error response.
 * @param {Response} response - HTTP response.
 * @param {number} status - HTTP status code.
 * @param {string} code - Stable API error code.
 * @param {string} message - Safe error message.
 * @return {void} Nothing.
 */
function sendError(
  response: Response,
  status: number,
  code: string,
  message: string
): void {
  response.status(status).json(errorResponse(code, message));
}

/**
 * Validates and normalizes an AI tutor preview request.
 * @param {unknown} value - Untrusted request body.
 * @return {TutorInput | null} Validated input or null.
 */
function parseInput(value: unknown): TutorInput | null {
  if (!isRecord(value)) return null;

  const allowed = [
    "language",
    "question",
    "contentVersion",
    "courseId",
    "lessonId",
  ];

  if (Object.keys(value).some((key) => !allowed.includes(key))) {
    return null;
  }

  const {language, question, contentVersion, courseId, lessonId} = value;

  if (language !== "ar" && language !== "en") return null;

  if (
    typeof question !== "string" ||
    question.trim().length === 0 ||
    question.trim().length > 4000
  ) {
    return null;
  }

  if (
    typeof contentVersion !== "string" ||
    contentVersion.trim().length === 0 ||
    contentVersion.length > 80
  ) {
    return null;
  }

  if (
    courseId !== undefined &&
    (typeof courseId !== "string" || courseId.length > 120)
  ) {
    return null;
  }

  if (
    lessonId !== undefined &&
    (typeof lessonId !== "string" || lessonId.length > 120)
  ) {
    return null;
  }

  if (lessonId && !courseId) return null;

  return {
    language,
    question: question.trim(),
    contentVersion: contentVersion.trim(),
    ...(courseId ? {courseId} : {}),
    ...(lessonId ? {lessonId} : {}),
  };
}

/**
 * Resolves the permitted local AI service URL.
 * @return {string | null} Local service URL or null.
 */
function getLocalAiServiceUrl(): string | null {
  try {
    const url = new URL(
      process.env.AI_TUTOR_SERVICE_URL ?? "http://127.0.0.1:8090"
    );

    const allowedHosts = ["127.0.0.1", "localhost", "[::1]"];

    if (
      url.protocol !== "http:" ||
      !allowedHosts.includes(url.hostname) ||
      url.username ||
      url.password ||
      url.search ||
      url.hash
    ) {
      return null;
    }

    return url.toString().replace(/\/+$/, "");
  } catch {
    return null;
  }
}

export const aiTutorPreview = onRequest(
  {timeoutSeconds: 300, maxInstances: 1},
  async (request, response) => {
    response.set("Cache-Control", "no-store");

    if (request.method !== "POST") {
      response.set("Allow", "POST");
      sendError(
        response,
        405,
        "METHOD_NOT_SUPPORTED",
        "This HTTP method is not supported for this endpoint."
      );
      return;
    }

    // This preview must never be enabled in deployed Firebase Functions.
    if (
      process.env.FUNCTIONS_EMULATOR !== "true" ||
      process.env.AI_TUTOR_PREVIEW_ENABLED !== "true"
    ) {
      sendError(
        response,
        503,
        "AI_TUTOR_PREVIEW_DISABLED",
        "The AI tutor preview is disabled."
      );
      return;
    }

    const auth = await authorize(request, "admin");

    if (!auth.ok) {
      sendError(response, auth.status, auth.code, auth.message);
      return;
    }

    const input = parseInput(request.body);

    if (!input) {
      sendError(
        response,
        400,
        "AI_TUTOR_INVALID_REQUEST",
        "The AI tutor request is invalid."
      );
      return;
    }

    const serviceUrl = getLocalAiServiceUrl();
    const internalToken = process.env.AI_TUTOR_INTERNAL_TOKEN;

    if (!serviceUrl || !internalToken) {
      sendError(
        response,
        503,
        "AI_TUTOR_UNAVAILABLE",
        "The local AI service is not configured."
      );
      return;
    }

    const knowledgeBaseReleaseId =
      process.env.AI_TUTOR_KB_RELEASE_ID ??
      "N5-KB-BATCH-01-1.0.0";

    try {
      const upstream = await fetch(
        `${serviceUrl}/internal/v1/preview-answer`,
        {
          method: "POST",
          headers: {
            "Content-Type": "application/json",
            "X-AI-Internal-Token": internalToken,
          },
          body: JSON.stringify({
            ...input,
            knowledgeBaseReleaseId,
          }),
          signal: AbortSignal.timeout(250_000),
          redirect: "error",
        }
      );

      if (!upstream.ok) {
        console.warn(
          "[aiTutorPreview] AI service returned HTTP",
          upstream.status
        );

        sendError(
          response,
          503,
          "AI_TUTOR_UNAVAILABLE",
          "The local AI service could not complete the preview."
        );
        return;
      }

      const result: unknown = await upstream.json();

      if (
        !isRecord(result) ||
        typeof result.answerText !== "string" ||
        result.studentFacingEligible !== false ||
        result.semanticEntailment !== "not_performed" ||
        result.integrationStatus !== "development_preview_only" ||
        result.previewOnly !== true
      ) {
        sendError(
          response,
          502,
          "AI_TUTOR_INVALID_RESPONSE",
          "The local AI service returned an invalid preview response."
        );
        return;
      }

      response.status(200).json(successResponse(result));
    } catch (error) {
      if (
        error instanceof Error &&
        (error.name === "TimeoutError" || error.name === "AbortError")
      ) {
        sendError(
          response,
          504,
          "AI_TUTOR_TIMEOUT",
          "The local AI service took too long to respond."
        );
        return;
      }

      sendError(
        response,
        503,
        "AI_TUTOR_UNAVAILABLE",
        "The local AI service is temporarily unavailable."
      );
    }
  }
);
