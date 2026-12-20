//! Health check endpoint handler.

use std::time::{SystemTime, UNIX_EPOCH};

use serde::Serialize;

use crate::app::{ClientOs, ClientPlatform};
use crate::error::{AppError, ErrorBody};
use crate::response::{ServerResponse, ServerSuccess};
use crate::types::SafeInt;

/// Health status value returned by `GET /api/health`.
#[derive(Serialize, utoipa::ToSchema)]
#[serde(rename_all = "lowercase")]
pub(crate) enum HealthStatus {
    /// Service is healthy and accepting requests.
    Ok,
}

/// JSON payload returned by `GET /api/health`.
#[derive(Serialize, utoipa::ToSchema)]
#[serde(deny_unknown_fields)]
pub(crate) struct HealthResponse {
    #[schema(inline)]
    status: HealthStatus,
    timestamp: SafeInt,
}

/// Handles `GET /api/health` by returning server status and current epoch milliseconds.
///
/// # Errors
///
/// Returns [`AppError::SystemTimeError`] if the system clock precedes `UNIX_EPOCH`, or
/// [`AppError::TimestampOverflow`] if epoch milliseconds exceed [`SafeInt`] bounds.
#[utoipa::path(
    get,
    path = "/api/health",
    params(
        ("x-session-id" = String, Header, description = "Client session identifier"),
        ("x-client-platform" = ClientPlatform, Header, description = "Client shell/platform sending the request"),
        ("x-client-os" = ClientOs, Header, description = "Host operating system running the client"),
        ("x-client-version" = String, Header, description = "Client build or version string")
    ),
    responses(
        (status = 200, description = "Server health status", body = HealthResponse),
        (status = 400, description = "Invalid or missing mandatory request header", body = ErrorBody),
        (status = 500, description = "Internal server error", body = ErrorBody)
    )
)]
pub(crate) async fn health_handler() -> ServerResponse<HealthResponse> {
    let millis = SystemTime::now()
        .duration_since(UNIX_EPOCH)
        .map_err(|source| AppError::SystemTimeError {
            source,
            origin: "SERVER.ROUTE_HANDLER.HEALTH.SYS_TIME",
        })?
        .as_millis();

    let timestamp = SafeInt::try_from(millis).map_err(|err| AppError::TimestampOverflow {
        reason: err.to_string(),
        origin: "SERVER.ROUTE_HANDLER.HEALTH.SAFE_INT_OVERFLOW",
    })?;

    Ok(ServerSuccess::ok(HealthResponse {
        status: HealthStatus::Ok,
        timestamp,
    }))
}
