package com.rigix.app

import com.rigix.app.api.models.HealthResponse
import kotlinx.coroutines.test.runTest
import okhttp3.mockwebserver.MockResponse
import okhttp3.mockwebserver.MockWebServer
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Before
import org.junit.Test

/**
 * Unit tests for [HealthService] verifying `/api/health` response parsing
 * and typed [ApiError] handling.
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
    fun test_health_service_parses_ok_response() =
        runTest {
            server.enqueue(
                MockResponse()
                    .setResponseCode(200)
                    .setBody("""{"status":"ok","timestamp":1700000000000}"""),
            )

            val client =
                ApiClient(
                    ApiClientConfig(baseUrl = server.url("/").toString().trimEnd('/')),
                )
            val service = HealthService(client)
            val result = service.fetchHealth()

            assertEquals(HealthResponse.Status.ok, result.status)
            assertEquals(1700000000000L, result.timestamp)
            val recorded = server.takeRequest()
            assertEquals("GET", recorded.method)
            assertEquals("/api/health", recorded.path)
        }

    @Test
    fun test_health_service_throws_parse_error_on_malformed_json() =
        runTest {
            server.enqueue(
                MockResponse()
                    .setResponseCode(200)
                    .setBody("""{"unexpected":true}"""),
            )

            val client =
                ApiClient(
                    ApiClientConfig(baseUrl = server.url("/").toString().trimEnd('/')),
                )
            val service = HealthService(client)

            val error = runCatching { service.fetchHealth() }.exceptionOrNull()
            assertTrue(error is ApiError.ParseError)
        }

    @Test
    fun test_health_service_throws_parse_error_on_unknown_fields() =
        runTest {
            server.enqueue(
                MockResponse()
                    .setResponseCode(200)
                    .setBody("""{"status":"ok","timestamp":1700000000000,"extra":"drift"}"""),
            )

            val client =
                ApiClient(
                    ApiClientConfig(baseUrl = server.url("/").toString().trimEnd('/')),
                )
            val service = HealthService(client)

            val error = runCatching { service.fetchHealth() }.exceptionOrNull()
            assertTrue(error is ApiError.ParseError)
        }

    @Test
    fun test_health_service_throws_parse_error_on_missing_required_fields() =
        runTest {
            server.enqueue(
                MockResponse()
                    .setResponseCode(200)
                    .setBody("""{"status":"ok"}"""),
            )

            val client =
                ApiClient(
                    ApiClientConfig(baseUrl = server.url("/").toString().trimEnd('/')),
                )
            val service = HealthService(client)

            val error = runCatching { service.fetchHealth() }.exceptionOrNull()
            assertTrue(error is ApiError.ParseError)
        }

    @Test
    fun test_health_service_propagates_http_error() =
        runTest {
            server.enqueue(MockResponse().setResponseCode(500).setBody("Internal Server Error"))

            val client =
                ApiClient(
                    ApiClientConfig(baseUrl = server.url("/").toString().trimEnd('/')),
                )
            val service = HealthService(client)

            val error = runCatching { service.fetchHealth() }.exceptionOrNull()
            assertTrue(error is ApiError.HttpError)
            assertEquals(500, (error as ApiError.HttpError).statusCode)
        }

    @Test
    fun test_health_service_throws_parse_error_on_wrong_field_types() =
        runTest {
            server.enqueue(
                MockResponse()
                    .setResponseCode(200)
                    .setBody("""{"status":"ok","timestamp":"not-a-long"}"""),
            )

            val client = ApiClient(ApiClientConfig(baseUrl = server.url("/").toString().trimEnd('/')))
            val service = HealthService(client)

            val error = runCatching { service.fetchHealth() }.exceptionOrNull()
            assertTrue(error is ApiError.ParseError)
        }

    @Test
    fun test_health_service_throws_parse_error_on_null_required_field() =
        runTest {
            server.enqueue(
                MockResponse()
                    .setResponseCode(200)
                    .setBody("""{"status":null,"timestamp":1700000000000}"""),
            )

            val client = ApiClient(ApiClientConfig(baseUrl = server.url("/").toString().trimEnd('/')))
            val service = HealthService(client)

            val error = runCatching { service.fetchHealth() }.exceptionOrNull()
            assertTrue(error is ApiError.ParseError)
        }

    @Test
    fun test_health_service_throws_parse_error_on_invalid_enum_value() =
        runTest {
            server.enqueue(
                MockResponse()
                    .setResponseCode(200)
                    .setBody("""{"status":"degraded","timestamp":1700000000000}"""),
            )

            val client = ApiClient(ApiClientConfig(baseUrl = server.url("/").toString().trimEnd('/')))
            val service = HealthService(client)

            val error = runCatching { service.fetchHealth() }.exceptionOrNull()
            assertTrue(error is ApiError.ParseError)
        }

    @Test
    fun test_health_service_propagates_network_error() =
        runTest {
            val deadUrl = server.url("/").toString().trimEnd('/')
            server.shutdown()

            val client = ApiClient(ApiClientConfig(baseUrl = deadUrl))
            val service = HealthService(client)

            val error = runCatching { service.fetchHealth() }.exceptionOrNull()
            assertTrue(error is ApiError.NetworkError)
        }
}
