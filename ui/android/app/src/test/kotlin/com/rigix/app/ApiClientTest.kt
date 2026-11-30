package com.rigix.app

import kotlinx.coroutines.test.runTest
import okhttp3.mockwebserver.MockResponse
import okhttp3.mockwebserver.MockWebServer
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Before
import org.junit.Test

/**
 * Unit tests for [ApiClient] verifying default emulator host configuration,
 * client metadata headers, and typed [ApiError] mapping.
 */
class ApiClientTest {
    private lateinit var server: MockWebServer

    @Before
    fun setUp() {
        server = MockWebServer()
        server.start()
    }

    @After
    fun tearDown() {
        server.shutdown()
    }

    @Test
    fun test_api_client_default_base_url_targets_server_host() {
        assertEquals("http://192.168.1.2:8978", ApiClientConfig.DEFAULT_BASE_URL)
    }

    @Test
    fun test_api_client_sends_client_metadata_headers() = runTest {
        server.enqueue(
            MockResponse()
                .setResponseCode(200)
                .setBody("""{"ok":true}""")
        )

        val client = ApiClient(
            ApiClientConfig(
                baseUrl = server.url("/").toString().trimEnd('/'),
                sessionId = "sess-android-1",
                clientPlatform = "android",
                clientVersion = "0.1.0",
            )
        )
        client.getRaw("/api/ping")

        val recorded = server.takeRequest()
        assertEquals("/api/ping", recorded.path)
        assertEquals("sess-android-1", recorded.getHeader("X-Session-Id"))
        assertEquals("android", recorded.getHeader("X-Client-Platform"))
        assertEquals("0.1.0", recorded.getHeader("X-Client-Version"))
    }

    @Test
    fun test_api_client_throws_http_error_on_non_2xx() = runTest {
        server.enqueue(MockResponse().setResponseCode(503).setBody("Service Unavailable"))

        val client = ApiClient(
            ApiClientConfig(baseUrl = server.url("/").toString().trimEnd('/'))
        )

        val error = runCatching { client.getRaw("/api/health") }.exceptionOrNull()
        assertTrue(error is ApiError.HttpError)
        val httpError = error as ApiError.HttpError
        assertEquals(503, httpError.statusCode)
        assertEquals("Service Unavailable", httpError.body)
    }

    @Test
    fun test_api_client_throws_network_error_when_unreachable() = runTest {
        val deadUrl = server.url("/").toString().trimEnd('/')
        server.shutdown()

        val client = ApiClient(ApiClientConfig(baseUrl = deadUrl))

        val error = runCatching { client.getRaw("/api/health") }.exceptionOrNull()
        assertTrue(error is ApiError.NetworkError)
    }
}
