package com.rigix.app

import com.rigix.app.api.models.HealthResponse
import com.squareup.moshi.JsonDataException
import com.squareup.moshi.Moshi
import com.squareup.moshi.kotlin.reflect.KotlinJsonAdapterFactory
import java.io.IOException

/**
 * Service for querying `/api/health` using OpenAPI-generated [HealthResponse]
 * with strict Moshi validation (`failOnUnknown()`).
 *
 * @param client Shared [ApiClient] instance.
 */
class HealthService(
    private val client: ApiClient
) {
    private val adapter = Moshi.Builder()
        .addLast(KotlinJsonAdapterFactory())
        .build()
        .adapter(HealthResponse::class.java)
        .failOnUnknown()

    /**
     * Fetches and strictly validates the server health response.
     *
     * @return The generated [HealthResponse] model.
     * @throws ApiError.ParseError if unknown fields are present, required fields are missing, or JSON is invalid.
     * @throws ApiError.HttpError on non-2xx HTTP status.
     * @throws ApiError.NetworkError on connectivity failure.
     */
    suspend fun fetchHealth(): HealthResponse {
        val raw = client.getRaw("/api/health")
        return try {
            adapter.fromJson(raw)
                ?: throw ApiError.ParseError("Empty /api/health payload")
        } catch (err: JsonDataException) {
            throw ApiError.ParseError("Invalid /api/health payload", err)
        } catch (err: IOException) {
            throw ApiError.ParseError("Malformed JSON in /api/health payload", err)
        }
    }
}
