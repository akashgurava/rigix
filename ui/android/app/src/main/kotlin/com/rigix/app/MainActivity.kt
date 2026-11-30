package com.rigix.app

import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.compose.setContent
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.text.BasicText
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp

/**
 * Process-scoped dependency holder so [ApiClient] and [HealthMonitor] survive configuration changes.
 */
private object AppContainer {
    val apiClient: ApiClient by lazy {
        ApiClient(ApiClientConfig(baseUrl = BuildConfig.RIGIX_BASE_URL))
    }
    val healthMonitor: HealthMonitor by lazy {
        HealthMonitor(HealthService(apiClient))
    }
}

/**
 * Main entry point for the Rigix Android shell.
 */
class MainActivity : ComponentActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        setContent {
            HealthScreen(monitor = AppContainer.healthMonitor)
        }
    }
}

/**
 * Displays live server health status by polling [HealthMonitor].
 *
 * @param monitor [HealthMonitor] instance providing the live [HealthState] stream.
 */
@Composable
fun HealthScreen(monitor: HealthMonitor) {
    val scope = rememberCoroutineScope()
    DisposableEffect(monitor) {
        monitor.start(scope)
        onDispose {
            monitor.stop()
        }
    }

    val state by monitor.state.collectAsState()

    Box(
        modifier = Modifier
            .fillMaxSize()
            .padding(24.dp),
        contentAlignment = Alignment.Center
    ) {
        Column(
            horizontalAlignment = Alignment.CenterHorizontally,
            verticalArrangement = Arrangement.spacedBy(12.dp)
        ) {
            BasicText(
                text = "Rigix",
                style = TextStyle(fontSize = 28.sp, fontWeight = FontWeight.Bold)
            )
            when (val current = state) {
                is HealthState.Loading -> {
                    BasicText(
                        text = "Checking Server Health...",
                        style = TextStyle(fontSize = 18.sp)
                    )
                }
                is HealthState.Healthy -> {
                    BasicText(
                        text = "Server Healthy",
                        style = TextStyle(fontSize = 20.sp, fontWeight = FontWeight.SemiBold)
                    )
                    BasicText(
                        text = "Timestamp: ${current.timestamp}",
                        style = TextStyle(fontSize = 14.sp)
                    )
                }
                is HealthState.Unreachable -> {
                    BasicText(
                        text = "Server Unreachable",
                        style = TextStyle(fontSize = 20.sp, fontWeight = FontWeight.SemiBold)
                    )
                    BasicText(
                        text = current.error.message ?: "Connection failed",
                        style = TextStyle(fontSize = 14.sp)
                    )
                }
                is HealthState.Error -> {
                    BasicText(
                        text = "Server Error",
                        style = TextStyle(fontSize = 20.sp, fontWeight = FontWeight.SemiBold)
                    )
                    BasicText(
                        text = current.error.message ?: "Request failed",
                        style = TextStyle(fontSize = 14.sp)
                    )
                }
            }
        }
    }
}
