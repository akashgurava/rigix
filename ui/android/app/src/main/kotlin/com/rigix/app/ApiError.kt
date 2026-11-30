package com.rigix.app

import com.rigix.app.api.models.ErrorBody

/**
 * Typed error hierarchy for all Rigix API client and service operations.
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
     */
    class TimeoutError(
        message: String,
        cause: Throwable? = null
    ) : ApiError(message, cause)

    /**
     * Raised when a transport or connectivity failure prevents reaching the server.
     */
    class NetworkError(
        message: String,
        cause: Throwable? = null
    ) : ApiError(message, cause)

    /**
     * Raised when the response payload fails strict schema or JSON deserialization.
     */
    class ParseError(
        message: String,
        cause: Throwable? = null
    ) : ApiError(message, cause)
}
