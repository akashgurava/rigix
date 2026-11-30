package com.rigix.app

import kotlinx.coroutines.test.runTest
import okhttp3.mockwebserver.MockResponse
import okhttp3.mockwebserver.MockWebServer
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Before
import org.junit.Test

/**
 * Unit tests for [HealthService] verifying `/api/health` response parsing,
 * emulator host default base URL, and HTTP error handling.
 */
class HealthServiceTest {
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
    fun test_health_service_parses_ok_response() = runTest {
        server.enqueue(
            MockResponse()
                .setResponseCode(200)
                .setBody("""{"status":"ok","timestamp":1700000000000}""")
        )

        val service = HealthService(baseUrl = server.url("/").toString().trimEnd('/'))
        val result = service.fetchHealth()

        assertEquals("ok", result.status)
        assertEquals(1700000000000L, result.timestamp)
        val recorded = server.takeRequest()
        assertEquals("/api/health", recorded.path)
    }

    @Test
    fun test_health_service_default_base_url_targets_emulator_host() {
        assertEquals("http://10.0.2.2:8977", HealthService.DEFAULT_BASE_URL)
    }

    @Test(expected = Exception::class)
    fun test_health_service_throws_on_http_error() = runTest {
        server.enqueue(MockResponse().setResponseCode(500).setBody("Internal Server Error"))

        val service = HealthService(baseUrl = server.url("/").toString().trimEnd('/'))
        service.fetchHealth()
    }
}
