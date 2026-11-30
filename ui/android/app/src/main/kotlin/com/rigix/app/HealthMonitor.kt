package com.rigix.app

import com.rigix.app.api.models.HealthResponse
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Job
import kotlinx.coroutines.delay
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.isActive
import kotlinx.coroutines.launch

/**
 * Observable health state for the Rigix server connection.
 */
sealed interface HealthState {
    /** Initial state before the first health check completes. */
    data object Loading : HealthState

    /**
     * Server responded with `status == ok` at [timestamp].
     *
     * @property timestamp Server epoch milliseconds from `/api/health`.
     */
    data class Healthy(val timestamp: Long) : HealthState

    /**
     * Server could not be reached due to an [ApiError.NetworkError] or [ApiError.TimeoutError].
     *
     * @property error Underlying connectivity or timeout error.
     */
    data class Unreachable(val error: ApiError) : HealthState

    /**
     * Server responded with an HTTP or parse [error].
     *
     * @property error Underlying HTTP or schema parse error.
     */
    data class Error(val error: ApiError) : HealthState
}

/**
 * Continuously polls [HealthService] on a fixed interval and exposes [state].
 *
 * @param healthService Service used to query `/api/health`.
 * @param pollIntervalMs Delay in milliseconds between consecutive polls.
 */
class HealthMonitor(
    private val healthService: HealthService,
    private val pollIntervalMs: Long = DEFAULT_POLL_INTERVAL_MS
) {
    private val _state = MutableStateFlow<HealthState>(HealthState.Loading)

    /** Latest observed [HealthState]. */
    val state: StateFlow<HealthState> = _state.asStateFlow()

    private var pollingJob: Job? = null

    /**
     * Starts continuous polling in [scope]. No-op if polling is already active.
     *
     * @param scope [CoroutineScope] that owns the polling loop.
     */
    @Synchronized
    fun start(scope: CoroutineScope) {
        if (pollingJob?.isActive == true) return
        pollingJob = scope.launch {
            while (isActive) {
                pollOnce()
                delay(pollIntervalMs)
            }
        }
    }

    /**
     * Stops continuous polling.
     */
    @Synchronized
    fun stop() {
        pollingJob?.cancel()
        pollingJob = null
    }

    private suspend fun pollOnce() {
        try {
            val response = healthService.fetchHealth()
            if (response.status == HealthResponse.Status.ok) {
                _state.value = HealthState.Healthy(response.timestamp)
            } else {
                _state.value = HealthState.Error(
                    ApiError.ParseError("Unexpected health status: ${response.status}")
                )
            }
        } catch (err: ApiError.NetworkError) {
            println("RigixHealth: NetworkError: ${err.message} (${err.cause})")
            _state.value = HealthState.Unreachable(err)
        } catch (err: ApiError.TimeoutError) {
            println("RigixHealth: TimeoutError: ${err.message} (${err.cause})")
            _state.value = HealthState.Unreachable(err)
        } catch (err: ApiError) {
            println("RigixHealth: ApiError: ${err.message} (${err.cause})")
            _state.value = HealthState.Error(err)
        } catch (err: CancellationException) {
            throw err
        } catch (err: Exception) {
            println("RigixHealth: Unexpected: ${err.message} (${err})")
            _state.value = HealthState.Error(
                ApiError.ParseError(err.message ?: "Unexpected health check failure", err)
            )
        }
    }

    companion object {
        /** Default polling interval in milliseconds (5 seconds). */
        const val DEFAULT_POLL_INTERVAL_MS = 5_000L
    }
}
