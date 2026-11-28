//! Health check endpoint handler.

use std::time::{SystemTime, UNIX_EPOCH};

use serde::Serialize;

use crate::error::{AppError, ErrorBody};
use crate::response::{ServerResponse, ServerSuccess};

/// Health status value returned by `GET /api/health`.
#[derive(Serialize, utoipa::ToSchema)]
#[serde(rename_all = "lowercase")]
pub(crate) enum HealthStatus {
    Ok,
}

/// JSON payload returned by `GET /api/health`.
#[derive(Serialize, utoipa::ToSchema)]
#[serde(deny_unknown_fields)]
pub(crate) struct HealthResponse {
    #[schema(inline)]
    status: HealthStatus,
    timestamp: i64,
}

/// Handles `GET /api/health` by returning server status and current epoch milliseconds.
#[utoipa::path(
    get,
    path = "/api/health",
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

    let timestamp = i64::try_from(millis).map_err(|source| AppError::TimestampOverflow {
        source,
        origin: "SERVER.ROUTE_HANDLER.HEALTH.TIMESTAMP_OVERFLOW",
    })?;

    Ok(ServerSuccess::ok(HealthResponse {
        status: HealthStatus::Ok,
        timestamp,
    }))
}
