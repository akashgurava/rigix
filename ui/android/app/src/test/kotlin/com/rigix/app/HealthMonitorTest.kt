package com.rigix.app

import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.test.StandardTestDispatcher
import kotlinx.coroutines.test.advanceTimeBy
import kotlinx.coroutines.test.runCurrent
import kotlinx.coroutines.test.runTest
import okhttp3.mockwebserver.MockResponse
import okhttp3.mockwebserver.MockWebServer
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Before
import org.junit.Test

/**
 * Unit tests for [HealthMonitor] verifying continuous `/api/health` polling,
 * [HealthState] transitions, and recovery after transient failures.
 */
@OptIn(ExperimentalCoroutinesApi::class)
class HealthMonitorTest {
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
    fun test_health_monitor_starts_in_loading_and_transitions_to_healthy() =
        runTest {
            server.enqueue(
                MockResponse()
                    .setResponseCode(200)
                    .setBody("""{"status":"ok","timestamp":1700000000000}"""),
            )

            val client =
                ApiClient(
                    config = ApiClientConfig(baseUrl = server.url("/").toString().trimEnd('/')),
                    ioDispatcher = StandardTestDispatcher(testScheduler),
                )
            val monitor = HealthMonitor(HealthService(client), pollIntervalMs = 5_000L)

            assertEquals(HealthState.Loading, monitor.state.value)

            monitor.start(this)
            runCurrent()

            val state = monitor.state.value
            assertTrue(state is HealthState.Healthy)
            assertEquals(1700000000000L, (state as HealthState.Healthy).timestamp)
            monitor.stop()
        }

    @Test
    fun test_health_monitor_polls_continuously_and_updates_timestamp() =
        runTest {
            server.enqueue(
                MockResponse()
                    .setResponseCode(200)
                    .setBody("""{"status":"ok","timestamp":1700000000000}"""),
            )
            server.enqueue(
                MockResponse()
                    .setResponseCode(200)
                    .setBody("""{"status":"ok","timestamp":1700000005000}"""),
            )

            val client =
                ApiClient(
                    config = ApiClientConfig(baseUrl = server.url("/").toString().trimEnd('/')),
                    ioDispatcher = StandardTestDispatcher(testScheduler),
                )
            val monitor = HealthMonitor(HealthService(client), pollIntervalMs = 5_000L)

            monitor.start(this)
            runCurrent()
            assertEquals(1700000000000L, (monitor.state.value as HealthState.Healthy).timestamp)

            advanceTimeBy(5_000L)
            runCurrent()
            assertEquals(1700000005000L, (monitor.state.value as HealthState.Healthy).timestamp)
            monitor.stop()
        }

    @Test
    fun test_health_monitor_transitions_to_error_on_http_error_and_recovers() =
        runTest {
            server.enqueue(MockResponse().setResponseCode(503).setBody("Down"))
            server.enqueue(
                MockResponse()
                    .setResponseCode(200)
                    .setBody("""{"status":"ok","timestamp":1700000010000}"""),
            )

            val client =
                ApiClient(
                    config = ApiClientConfig(baseUrl = server.url("/").toString().trimEnd('/')),
                    ioDispatcher = StandardTestDispatcher(testScheduler),
                )
            val monitor = HealthMonitor(HealthService(client), pollIntervalMs = 5_000L)

            monitor.start(this)
            runCurrent()
            assertTrue(monitor.state.value is HealthState.Error)

            advanceTimeBy(5_000L)
            runCurrent()
            val recovered = monitor.state.value
            assertTrue(recovered is HealthState.Healthy)
            assertEquals(1700000010000L, (recovered as HealthState.Healthy).timestamp)
            monitor.stop()
        }

    @Test
    fun test_health_monitor_transitions_to_unreachable_on_network_error() =
        runTest {
            val deadUrl = server.url("/").toString().trimEnd('/')
            server.shutdown()

            val client =
                ApiClient(
                    config = ApiClientConfig(baseUrl = deadUrl),
                    ioDispatcher = StandardTestDispatcher(testScheduler),
                )
            val monitor = HealthMonitor(HealthService(client), pollIntervalMs = 5_000L)

            monitor.start(this)
            runCurrent()
            assertTrue(monitor.state.value is HealthState.Unreachable)
            monitor.stop()
        }

    @Test
    fun test_health_monitor_transitions_to_error_on_parse_error() =
        runTest {
            server.enqueue(MockResponse().setResponseCode(200).setBody("{not-json"))

            val client =
                ApiClient(
                    config = ApiClientConfig(baseUrl = server.url("/").toString().trimEnd('/')),
                    ioDispatcher = StandardTestDispatcher(testScheduler),
                )
            val monitor = HealthMonitor(HealthService(client), pollIntervalMs = 5_000L)

            monitor.start(this)
            runCurrent()
            val state = monitor.state.value
            assertTrue(state is HealthState.Error)
            assertTrue((state as HealthState.Error).error is ApiError.ParseError)
            monitor.stop()
        }

    @Test
    fun test_health_monitor_stop_cancels_polling_and_restart_resumes() =
        runTest {
            server.enqueue(
                MockResponse().setResponseCode(200).setBody("""{"status":"ok","timestamp":1700000000000}"""),
            )
            server.enqueue(
                MockResponse().setResponseCode(200).setBody("""{"status":"ok","timestamp":1700000005000}"""),
            )

            val client =
                ApiClient(
                    config = ApiClientConfig(baseUrl = server.url("/").toString().trimEnd('/')),
                    ioDispatcher = StandardTestDispatcher(testScheduler),
                )
            val monitor = HealthMonitor(HealthService(client), pollIntervalMs = 5_000L)

            monitor.start(this)
            runCurrent()
            assertEquals(1, server.requestCount)

            monitor.stop()
            advanceTimeBy(15_000L)
            runCurrent()
            assertEquals(1, server.requestCount)

            monitor.start(this)
            runCurrent()
            assertEquals(2, server.requestCount)
            monitor.stop()
        }

    @Test
    fun test_health_monitor_double_start_is_idempotent() =
        runTest {
            server.enqueue(
                MockResponse().setResponseCode(200).setBody("""{"status":"ok","timestamp":1700000000000}"""),
            )

            val client =
                ApiClient(
                    config = ApiClientConfig(baseUrl = server.url("/").toString().trimEnd('/')),
                    ioDispatcher = StandardTestDispatcher(testScheduler),
                )
            val monitor = HealthMonitor(HealthService(client), pollIntervalMs = 5_000L)

            monitor.start(this)
            monitor.start(this)
            runCurrent()
            assertEquals(1, server.requestCount)
            monitor.stop()
        }

    @Test
    fun test_health_monitor_default_poll_interval_is_five_seconds() {
        assertEquals(5_000L, HealthMonitor.DEFAULT_POLL_INTERVAL_MS)
    }

    @Test
    fun test_health_monitor_scope_cancellation_stops_polling_cleanly() =
        runTest {
            server.enqueue(
                MockResponse().setResponseCode(200).setBody("""{"status":"ok","timestamp":1700000000000}"""),
            )

            val client =
                ApiClient(
                    config = ApiClientConfig(baseUrl = server.url("/").toString().trimEnd('/')),
                    ioDispatcher = StandardTestDispatcher(testScheduler),
                )
            val monitor = HealthMonitor(HealthService(client), pollIntervalMs = 5_000L)
            val childJob = kotlinx.coroutines.Job()
            val childScope = kotlinx.coroutines.CoroutineScope(coroutineContext + childJob)

            monitor.start(childScope)
            runCurrent()
            assertTrue(monitor.state.value is HealthState.Healthy)

            childJob.cancel()
            advanceTimeBy(10_000L)
            runCurrent()
            assertEquals(1, server.requestCount)
            assertTrue(monitor.state.value is HealthState.Healthy)
        }

    @Test
    fun test_health_monitor_transitions_to_unreachable_on_timeout_error() =
        runTest {
            server.enqueue(MockResponse().setSocketPolicy(okhttp3.mockwebserver.SocketPolicy.NO_RESPONSE))

            val shortTimeoutClient =
                okhttp3.OkHttpClient
                    .Builder()
                    .readTimeout(50, java.util.concurrent.TimeUnit.MILLISECONDS)
                    .build()
            val client =
                ApiClient(
                    config = ApiClientConfig(baseUrl = server.url("/").toString().trimEnd('/')),
                    baseHttpClient = shortTimeoutClient,
                    ioDispatcher = StandardTestDispatcher(testScheduler),
                )
            val monitor = HealthMonitor(HealthService(client), pollIntervalMs = 5_000L)

            monitor.start(this)
            runCurrent()
            val state = monitor.state.value
            assertTrue(state is HealthState.Unreachable)
            assertTrue((state as HealthState.Unreachable).error is ApiError.TimeoutError)
            monitor.stop()
        }
}
