package com.rigix.app

/**
 * Typed error hierarchy for all Rigix API client and service operations.
 */
sealed class ApiError(message: String, cause: Throwable? = null) : Exception(message, cause) {
    /**
     * Raised when the server responds with a non-2xx HTTP status code.
     */
    class HttpError(
        val statusCode: Int,
        val body: String?
    ) : ApiError("HTTP $statusCode: ${body.orEmpty()}")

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
