package com.rigix.app

import com.rigix.app.api.apis.DefaultApi
import com.rigix.app.api.models.ClientOs
import com.rigix.app.api.models.ClientPlatform
import com.rigix.app.api.models.ErrorBody
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.launch
import kotlinx.coroutines.test.runTest
import okhttp3.OkHttpClient
import okhttp3.mockwebserver.MockResponse
import okhttp3.mockwebserver.MockWebServer
import okhttp3.mockwebserver.SocketPolicy
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertTrue
import org.junit.Before
import org.junit.Test
import java.util.UUID
import java.util.concurrent.TimeUnit

/**
 * Unit tests for [ApiClient] verifying default server configuration,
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

    private fun healthCall(
        client: ApiClient,
        api: DefaultApi,
    ) = api.healthHandler(
        xSessionId = client.config.sessionId,
        xClientPlatform = client.config.clientPlatform,
        xClientOs = client.config.clientOs,
        xClientVersion = client.config.clientVersion,
    )

    @Test
    fun test_api_client_default_base_url_targets_server_host() {
        assertEquals("http://192.168.1.2:8978", ApiClientConfig.DEFAULT_BASE_URL)
    }

    @Test
    fun test_api_client_sends_client_metadata_headers() =
        runTest {
            server.enqueue(
                MockResponse()
                    .setResponseCode(200)
                    .setBody("""{"status":"ok","timestamp":1700000000000}"""),
            )

            val client =
                ApiClient(
                    ApiClientConfig(
                        baseUrl = server.url("/").toString().trimEnd('/'),
                        sessionId = "sess-android-1",
                        clientPlatform = ClientPlatform.android,
                        clientOs = ClientOs.android,
                        clientVersion = "0.1.0",
                    ),
                )
            val api = client.create<DefaultApi>()
            client.execute(healthCall(client, api))

            val recorded = server.takeRequest()
            assertEquals("/api/health", recorded.path)
            assertEquals("sess-android-1", recorded.getHeader("X-Session-Id"))
            assertEquals("android", recorded.getHeader("X-Client-Platform"))
            assertEquals("android", recorded.getHeader("X-Client-Os"))
            assertEquals("0.1.0", recorded.getHeader("X-Client-Version"))
        }

    @Test
    fun test_api_client_throws_http_error_on_non_2xx() =
        runTest {
            server.enqueue(MockResponse().setResponseCode(503).setBody("Service Unavailable"))

            val client =
                ApiClient(
                    ApiClientConfig(baseUrl = server.url("/").toString().trimEnd('/')),
                )
            val api = client.create<DefaultApi>()

            val error = runCatching { client.execute(healthCall(client, api)) }.exceptionOrNull()
            assertTrue(error is ApiError.HttpError)
            val httpError = error as ApiError.HttpError
            assertEquals(503, httpError.statusCode)
            assertEquals("Service Unavailable", httpError.body)
        }

    @Test
    fun test_api_client_throws_network_error_when_unreachable() =
        runTest {
            val deadUrl = server.url("/").toString().trimEnd('/')
            server.shutdown()

            val client = ApiClient(ApiClientConfig(baseUrl = deadUrl))
            val api = client.create<DefaultApi>()

            val error = runCatching { client.execute(healthCall(client, api)) }.exceptionOrNull()
            assertTrue(error is ApiError.NetworkError)
        }

    @Test
    fun test_api_client_parses_structured_error_body_on_4xx() =
        runTest {
            server.enqueue(
                MockResponse()
                    .setResponseCode(400)
                    .setBody(
                        """
                        {
                          "code":"INVALID_REQUEST_HEADER",
                          "message":{"short":"Bad Request","extra":"Missing header"},
                          "request_id":null,
                          "origin":null,
                          "repair_guide":null
                        }
                        """.trimIndent(),
                    ),
            )

            val client = ApiClient(ApiClientConfig(baseUrl = server.url("/").toString().trimEnd('/')))
            val api = client.create<DefaultApi>()

            val error = runCatching { client.execute(healthCall(client, api)) }.exceptionOrNull()
            assertTrue(error is ApiError.HttpError)
            val httpError = error as ApiError.HttpError
            assertEquals(400, httpError.statusCode)
            assertNotNull(httpError.errorBody)
            assertEquals(ErrorBody.Code.INVALID_REQUEST_HEADER, httpError.errorBody?.code)
            assertEquals("Bad Request", httpError.errorBody?.message?.short)
            assertEquals("Bad Request", httpError.message)
        }

    @Test
    fun test_api_client_throws_parse_error_on_malformed_json_syntax() =
        runTest {
            server.enqueue(MockResponse().setResponseCode(200).setBody("{not-json"))

            val client = ApiClient(ApiClientConfig(baseUrl = server.url("/").toString().trimEnd('/')))
            val api = client.create<DefaultApi>()

            val error = runCatching { client.execute(healthCall(client, api)) }.exceptionOrNull()
            assertTrue(error is ApiError.ParseError)
        }

    @Test
    fun test_api_client_throws_timeout_error_on_socket_timeout() =
        runTest {
            server.enqueue(MockResponse().setSocketPolicy(SocketPolicy.NO_RESPONSE))

            val shortTimeoutClient =
                OkHttpClient
                    .Builder()
                    .readTimeout(50, TimeUnit.MILLISECONDS)
                    .build()
            val client =
                ApiClient(
                    config = ApiClientConfig(baseUrl = server.url("/").toString().trimEnd('/')),
                    baseHttpClient = shortTimeoutClient,
                )
            val api = client.create<DefaultApi>()

            val error = runCatching { client.execute(healthCall(client, api)) }.exceptionOrNull()
            assertTrue(error is ApiError.TimeoutError)
        }

    @Test
    fun test_api_client_config_defaults_are_valid() {
        val config = ApiClientConfig()
        assertEquals("http://192.168.1.2:8978", config.baseUrl)
        assertEquals(ClientPlatform.android, config.clientPlatform)
        assertEquals(ClientOs.android, config.clientOs)
        assertEquals("0.1.0", config.clientVersion)
        assertNotNull(UUID.fromString(config.sessionId))
    }

    @Test
    fun test_api_client_normalizes_trailing_slash_base_url() =
        runTest {
            server.enqueue(
                MockResponse()
                    .setResponseCode(200)
                    .setBody("""{"status":"ok","timestamp":1700000000000}"""),
            )

            val client = ApiClient(ApiClientConfig(baseUrl = server.url("/").toString()))
            val api = client.create<DefaultApi>()
            client.execute(healthCall(client, api))

            assertEquals("/api/health", server.takeRequest().path)
        }

    @Test
    fun test_api_client_throws_parse_error_on_empty_204_body() =
        runTest {
            server.enqueue(MockResponse().setResponseCode(204))

            val client = ApiClient(ApiClientConfig(baseUrl = server.url("/").toString().trimEnd('/')))
            val api = client.create<DefaultApi>()

            val error = runCatching { client.execute(healthCall(client, api)) }.exceptionOrNull()
            assertTrue(error is ApiError.ParseError)
        }

    @Test
    fun test_api_client_propagates_cancellation_exception() =
        runTest {
            server.enqueue(MockResponse().setResponseCode(200).setBody("""{"status":"ok","timestamp":1}"""))

            val client =
                ApiClient(
                    config = ApiClientConfig(baseUrl = server.url("/").toString().trimEnd('/')),
                    ioDispatcher = kotlinx.coroutines.test.StandardTestDispatcher(testScheduler),
                )
            val api = client.create<DefaultApi>()

            var caught: Throwable? = null
            val job =
                launch(start = kotlinx.coroutines.CoroutineStart.UNDISPATCHED) {
                    try {
                        client.execute(healthCall(client, api))
                    } catch (err: Throwable) {
                        caught = err
                        throw err
                    }
                }
            job.cancel()
            job.join()
            assertTrue(caught is CancellationException)
        }

    @Test
    fun test_api_client_handles_http_error_with_blank_body() =
        runTest {
            server.enqueue(MockResponse().setResponseCode(500).setBody(""))

            val client = ApiClient(ApiClientConfig(baseUrl = server.url("/").toString().trimEnd('/')))
            val api = client.create<DefaultApi>()

            val error = runCatching { client.execute(healthCall(client, api)) }.exceptionOrNull()
            assertTrue(error is ApiError.HttpError)
            val httpError = error as ApiError.HttpError
            assertEquals(500, httpError.statusCode)
            assertEquals(null, httpError.errorBody)
        }

    @Test
    fun test_api_client_rejects_error_body_with_missing_required_fields() =
        runTest {
            server.enqueue(
                MockResponse()
                    .setResponseCode(400)
                    .setBody("""{"code":"INVALID_REQUEST_HEADER"}"""),
            )

            val client = ApiClient(ApiClientConfig(baseUrl = server.url("/").toString().trimEnd('/')))
            val api = client.create<DefaultApi>()

            val error = runCatching { client.execute(healthCall(client, api)) }.exceptionOrNull()
            assertTrue(error is ApiError.HttpError)
            assertEquals(null, (error as ApiError.HttpError).errorBody)
        }

    @Test
    fun test_api_client_rejects_error_body_with_wrong_field_types() =
        runTest {
            server.enqueue(
                MockResponse()
                    .setResponseCode(400)
                    .setBody("""{"code":123,"message":{"short":"Bad"}}"""),
            )

            val client = ApiClient(ApiClientConfig(baseUrl = server.url("/").toString().trimEnd('/')))
            val api = client.create<DefaultApi>()

            val error = runCatching { client.execute(healthCall(client, api)) }.exceptionOrNull()
            assertTrue(error is ApiError.HttpError)
            assertEquals(null, (error as ApiError.HttpError).errorBody)
        }

    @Test
    fun test_api_client_rejects_drifted_error_body_with_unknown_fields() =
        runTest {
            server.enqueue(
                MockResponse()
                    .setResponseCode(400)
                    .setBody(
                        """
                        {
                          "code":"INVALID_REQUEST_HEADER",
                          "message":{"short":"Bad Request","extra":null},
                          "request_id":null,
                          "origin":null,
                          "repair_guide":null,
                          "drift":"extra_field"
                        }
                        """.trimIndent(),
                    ),
            )

            val client = ApiClient(ApiClientConfig(baseUrl = server.url("/").toString().trimEnd('/')))
            val api = client.create<DefaultApi>()

            val error = runCatching { client.execute(healthCall(client, api)) }.exceptionOrNull()
            assertTrue(error is ApiError.HttpError)
            val httpError = error as ApiError.HttpError
            assertEquals(400, httpError.statusCode)
            assertEquals(null, httpError.errorBody)
        }

    @Test
    fun test_api_client_rejects_drifted_nested_error_message_with_unknown_fields() =
        runTest {
            server.enqueue(
                MockResponse()
                    .setResponseCode(400)
                    .setBody(
                        """
                        {
                          "code":"INVALID_REQUEST_HEADER",
                          "message":{"short":"Bad Request","extra":null,"nested_drift":true},
                          "request_id":null,
                          "origin":null,
                          "repair_guide":null
                        }
                        """.trimIndent(),
                    ),
            )

            val client = ApiClient(ApiClientConfig(baseUrl = server.url("/").toString().trimEnd('/')))
            val api = client.create<DefaultApi>()

            val error = runCatching { client.execute(healthCall(client, api)) }.exceptionOrNull()
            assertTrue(error is ApiError.HttpError)
            val httpError = error as ApiError.HttpError
            assertEquals(400, httpError.statusCode)
            assertEquals(null, httpError.errorBody)
        }
}
