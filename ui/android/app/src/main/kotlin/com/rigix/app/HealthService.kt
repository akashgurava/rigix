package com.rigix.app

import com.rigix.app.api.apis.DefaultApi
import com.rigix.app.api.models.HealthResponse

/**
 * Service for querying `/api/health` using the OpenAPI-generated [DefaultApi]
 * and [HealthResponse] model.
 *
 * @param client Shared [ApiClient] instance.
 */
class HealthService(
    private val client: ApiClient,
) {
    private val api: DefaultApi = client.create<DefaultApi>()

    /**
     * Fetches and strictly validates the server health response.
     *
     * @return The generated [HealthResponse] model.
     * @throws ApiError.ParseError if unknown fields are present, required fields are missing, or JSON is invalid.
     * @throws ApiError.HttpError on non-2xx HTTP status.
     * @throws ApiError.TimeoutError on socket/read/connect timeouts.
     * @throws ApiError.NetworkError on connectivity failure.
     */
    suspend fun fetchHealth(): HealthResponse =
        client.execute(
            api.healthHandler(
                xSessionId = client.config.sessionId,
                xClientPlatform = client.config.clientPlatform,
                xClientOs = client.config.clientOs,
                xClientVersion = client.config.clientVersion,
            ),
        )
}
