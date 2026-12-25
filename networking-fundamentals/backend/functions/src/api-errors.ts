/**
 * Stable API error identifiers.
 *
 * These codes are part of the public HTTP contract. Once a code is
 * released to a client it must not be renamed or repurposed; add a new
 * code instead.
 */
export type ApiErrorCode =
  | "UNAUTHENTICATED"
  | "INVALID_TOKEN"
  | "FORBIDDEN"
  | "METHOD_NOT_ALLOWED"
  | "METHOD_NOT_SUPPORTED"
  | "AUTH_SERVICE_UNAVAILABLE"
  | "PROFILE_UNAVAILABLE"
  | "DELETION_UNAVAILABLE"
  | "INVALID_REQUEST"
  | "NOT_FOUND"
  | "STATE_CONFLICT"
  | "COOLDOWN_ACTIVE"
  | "IDEMPOTENCY_KEY_CONFLICT"
  | "ANSWER_REVISION_CONFLICT"
  | "SERVICE_UNAVAILABLE";

/**
 * Canonical definition of one API error code.
 */
export type ApiErrorDefinition = {
  status: 400 | 401 | 403 | 404 | 405 | 409 | 503;
  message: string;
};

/**
 * Authoritative error code to HTTP status and message mapping.
 *
 * The messages here must stay byte-identical to the messages currently
 * asserted by the HTTP tests and documented in api-contract.md.
 */
export const API_ERRORS: Record<ApiErrorCode, ApiErrorDefinition> = {
  UNAUTHENTICATED: {
    status: 401,
    message: "A valid Bearer token is required.",
  },
  INVALID_TOKEN: {
    status: 401,
    message: "The authentication token is invalid.",
  },
  FORBIDDEN: {
    status: 403,
    message: "You do not have permission to access this resource.",
  },
  METHOD_NOT_ALLOWED: {
    status: 405,
    message: "Only GET requests are supported.",
  },
  METHOD_NOT_SUPPORTED: {
    status: 405,
    message: "This HTTP method is not supported for this endpoint.",
  },
  AUTH_SERVICE_UNAVAILABLE: {
    status: 503,
    message: "Authorization service is temporarily unavailable.",
  },
  PROFILE_UNAVAILABLE: {
    status: 503,
    message: "The profile service is temporarily unavailable.",
  },
  DELETION_UNAVAILABLE: {
    status: 503,
    message: "The account deletion service is temporarily unavailable.",
  },
  INVALID_REQUEST: {
    status: 400,
    message: "The request is invalid.",
  },
  NOT_FOUND: {
    status: 404,
    message: "The requested resource was not found.",
  },
  STATE_CONFLICT: {
    status: 409,
    message: "The requested operation conflicts with current state.",
  },
  COOLDOWN_ACTIVE: {
    status: 409,
    message: "This quiz is temporarily unavailable.",
  },
  IDEMPOTENCY_KEY_CONFLICT: {
    status: 409,
    message: "The idempotency key was used for a different request.",
  },
  ANSWER_REVISION_CONFLICT: {
    status: 409,
    message: "The answer changed; reload the acknowledged answer.",
  },
  SERVICE_UNAVAILABLE: {
    status: 503,
    message: "The service is temporarily unavailable.",
  },
};

/**
 * Returns the definition for a known API error code.
 *
 * @param {ApiErrorCode} code - Stable error identifier.
 * @return {ApiErrorDefinition} HTTP status and canonical message.
 */
export function apiError(code: ApiErrorCode): ApiErrorDefinition {
  return API_ERRORS[code];
}
