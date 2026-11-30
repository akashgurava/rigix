package com.rigix.app

import kotlinx.serialization.Serializable
import kotlinx.serialization.SerializationException
import kotlinx.serialization.json.Json

/**
 * Strict response payload returned by `GET /api/health`.
 */
@Serializable
data class HealthResponse(
    val status: String,
    val timestamp: Long
)

/**
 * Service for querying `/api/health` with strict schema validation.
 */
class HealthService(
    private val client: ApiClient
) {
    private val strictJson = Json {
        ignoreUnknownKeys = false
        isLenient = false
    }

    /**
     * Fetches and strictly validates the server health response.
     *
     * @throws ApiError.ParseError if unknown fields are present or required fields are missing.
     * @throws ApiError.HttpError on non-2xx HTTP status.
     * @throws ApiError.NetworkError on connectivity failure.
     */
    suspend fun fetchHealth(): HealthResponse {
        val raw = client.getRaw("/api/health")
        return try {
            strictJson.decodeFromString(HealthResponse.serializer(), raw)
        } catch (err: SerializationException) {
            throw ApiError.ParseError("Invalid /api/health payload", err)
        }
    }
}
