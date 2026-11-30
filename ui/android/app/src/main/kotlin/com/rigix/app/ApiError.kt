package com.rigix.app

import com.rigix.app.api.models.ErrorBody

/**
 * Typed error hierarchy for all Rigix API client and service operations.
 *
 * @param message Human-readable error summary.
 * @param cause Underlying throwable, if any.
 */
sealed class ApiError(message: String, cause: Throwable? = null) : Exception(message, cause) {
    /**
     * Raised when the server responds with a non-2xx HTTP status code.
     *
     * @property statusCode HTTP status code returned by the server.
     * @property body Raw response body string, if any.
     * @property errorBody Parsed OpenAPI [ErrorBody] when the response matches the server error schema.
     */
    class HttpError(
        val statusCode: Int,
        val body: String?,
        val errorBody: ErrorBody? = null
    ) : ApiError(errorBody?.message?.short ?: "HTTP $statusCode: ${body.orEmpty()}")

    /**
     * Raised when a request exceeds the configured socket/read/connect timeout.
     *
     * @param message Human-readable timeout description.
     * @param cause Underlying timeout exception, if any.
     */
    class TimeoutError(
        message: String,
        cause: Throwable? = null
    ) : ApiError(message, cause)

    /**
     * Raised when a transport or connectivity failure prevents reaching the server.
     *
     * @param message Human-readable network error description.
     * @param cause Underlying I/O exception, if any.
     */
    class NetworkError(
        message: String,
        cause: Throwable? = null
    ) : ApiError(message, cause)

    /**
     * Raised when the response payload fails strict schema or JSON deserialization.
     *
     * @param message Human-readable parse error description.
     * @param cause Underlying serialization exception, if any.
     */
    class ParseError(
        message: String,
        cause: Throwable? = null
    ) : ApiError(message, cause)
}
