export type ApiSuccess<T> = {
  success: true;
  data: T;
};

export type ApiFailure = {
  success: false;
  error: {
    code: string;
    message: string;
    details?: unknown;
  };
};

/**
 * Builds a standardized successful API response.
 *
 * @param {T} data - Response payload.
 * @return {ApiSuccess<T>} Successful response envelope.
 */
export function successResponse<T>(data: T): ApiSuccess<T> {
  return {
    success: true,
    data,
  };
}

/**
 * Builds a standardized API error response.
 *
 * `details` is omitted entirely unless supplied, so N0-N3 error envelopes
 * keep their exact `{code, message}` shape.
 *
 * @param {string} code - Stable error identifier.
 * @param {string} message - Human-readable error message.
 * @param {unknown} [details] - Optional conflict metadata.
 * @return {ApiFailure} Error response envelope.
 */
export function errorResponse(
  code: string,
  message: string,
  details?: unknown
): ApiFailure {
  if (details === undefined) {
    return {
      success: false,
      error: {
        code,
        message,
      },
    };
  }

  return {
    success: false,
    error: {
      code,
      message,
      details,
    },
  };
}
