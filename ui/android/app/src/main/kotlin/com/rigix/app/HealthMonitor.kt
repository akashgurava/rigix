package com.rigix.app

import com.rigix.app.api.models.HealthResponse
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
    data object Loading : HealthState
    data class Healthy(val timestamp: Long) : HealthState
    data class Unreachable(val error: ApiError.NetworkError) : HealthState
    data class Error(val error: ApiError) : HealthState
}

/**
 * Continuously polls [HealthService] on a fixed interval and exposes [state].
 */
class HealthMonitor(
    private val healthService: HealthService,
    private val pollIntervalMs: Long = DEFAULT_POLL_INTERVAL_MS
) {
    private val _state = MutableStateFlow<HealthState>(HealthState.Loading)
    val state: StateFlow<HealthState> = _state.asStateFlow()

    private var pollingJob: Job? = null

    /**
     * Starts continuous polling in [scope].
     */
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
            _state.value = HealthState.Unreachable(err)
        } catch (err: ApiError) {
            _state.value = HealthState.Error(err)
        }
    }

    companion object {
        const val DEFAULT_POLL_INTERVAL_MS = 5_000L
    }
}
