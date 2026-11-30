package com.rigix.app

import kotlinx.coroutines.CoroutineDispatcher
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import okhttp3.OkHttpClient
import okhttp3.Request
import java.io.IOException

/**
 * Configuration for [ApiClient], defaulting to the Android Emulator host loopback.
 */
data class ApiClientConfig(
    val baseUrl: String = DEFAULT_BASE_URL,
    val sessionId: String? = null,
    val clientPlatform: String = "android",
    val clientVersion: String = "0.1.0"
) {
    companion object {
        const val DEFAULT_BASE_URL = "http://10.0.2.2:8977"
    }
}

/**
 * Shared HTTP client for communicating with the Rigix server.
 */
class ApiClient(
    val config: ApiClientConfig = ApiClientConfig(),
    private val httpClient: OkHttpClient = OkHttpClient(),
    private val ioDispatcher: CoroutineDispatcher = Dispatchers.IO
) {
    /**
     * Executes an HTTP GET request to [path] and returns the raw response body string.
     *
     * @throws ApiError.HttpError on non-2xx responses.
     * @throws ApiError.NetworkError on transport/connectivity failures.
     */
    suspend fun getRaw(path: String): String = withContext(ioDispatcher) {
        val normalizedBase = config.baseUrl.trimEnd('/')
        val normalizedPath = if (path.startsWith("/")) path else "/$path"
        val requestBuilder = Request.Builder()
            .url("$normalizedBase$normalizedPath")
            .header("X-Client-Platform", config.clientPlatform)
            .header("X-Client-Version", config.clientVersion)

        config.sessionId?.let { sessionId ->
            requestBuilder.header("X-Session-Id", sessionId)
        }

        try {
            httpClient.newCall(requestBuilder.build()).execute().use { response ->
                val bodyString = response.body?.string()
                if (!response.isSuccessful) {
                    throw ApiError.HttpError(response.code, bodyString)
                }
                bodyString ?: throw ApiError.ParseError("Empty response body for $normalizedPath")
            }
        } catch (err: ApiError) {
            throw err
        } catch (err: IOException) {
            throw ApiError.NetworkError("Network request failed for $normalizedPath", err)
        }
    }
}
