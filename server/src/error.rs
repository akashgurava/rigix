//! Granular server error types and single-point HTTP error response conversion.

use axum::{
    Json,
    http::StatusCode,
    response::{IntoResponse, Response},
};
use serde::Serialize;
use thiserror::Error;

use crate::app::{REQUEST_ID, UNKNOWN_REQUEST_HEADER};
use crate::config::ConfigError;

/// Top-level public error type for Rigix server startup and runtime failures.
#[derive(Debug, Error)]
pub enum RigixError {
    /// Environment configuration resolution or validation failed.
    #[error(transparent)]
    ConfigError(#[from] ConfigError),
    /// Server socket binding or serving failed.
    #[error(transparent)]
    Io(#[from] std::io::Error),
}

/// Machine-readable error codes emitted in HTTP error responses.
#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, utoipa::ToSchema)]
#[serde(rename_all = "SCREAMING_SNAKE_CASE")]
pub(crate) enum ErrorCode {
    /// A mandatory request header was missing, non-UTF-8, or invalid.
    InvalidRequestHeader,
    /// System clock failed to compute duration since `UNIX_EPOCH`.
    SystemTimeError,
    /// Millisecond timestamp exceeded [`crate::types::SafeInt`] bounds.
    TimestampOverflow,
}

impl ErrorCode {
    const fn as_str(self) -> &'static str {
        match self {
            ErrorCode::InvalidRequestHeader => "INVALID_REQUEST_HEADER",
            ErrorCode::SystemTimeError => "SYSTEM_TIME_ERROR",
            ErrorCode::TimestampOverflow => "TIMESTAMP_OVERFLOW",
        }
    }

    fn repair_guide(self) -> String {
        format!("docs/errors.md#{}", self.as_str())
    }
}

/// Granular application errors with searchable codes and call-site origin tracking.
#[derive(Debug, Error)]
pub(crate) enum AppError {
    /// A mandatory request header was missing, non-UTF-8, or failed validation.
    #[error("Invalid or missing request header `{header}`: {reason}")]
    InvalidRequestHeader {
        header: &'static str,
        reason: String,
        origin: &'static str,
    },
    /// Failed to compute duration since `UNIX_EPOCH`.
    #[error("System time error: {source}")]
    SystemTimeError {
        #[source]
        source: std::time::SystemTimeError,
        origin: &'static str,
    },
    /// Millisecond timestamp exceeded [`crate::types::SafeInt`] bounds.
    #[error("Timestamp overflow: {reason}")]
    TimestampOverflow {
        reason: String,
        origin: &'static str,
    },
}

impl AppError {
    fn code(&self) -> ErrorCode {
        match self {
            AppError::InvalidRequestHeader { .. } => ErrorCode::InvalidRequestHeader,
            AppError::SystemTimeError { .. } => ErrorCode::SystemTimeError,
            AppError::TimestampOverflow { .. } => ErrorCode::TimestampOverflow,
        }
    }

    fn origin(&self) -> &'static str {
        match self {
            AppError::InvalidRequestHeader { origin, .. }
            | AppError::SystemTimeError { origin, .. }
            | AppError::TimestampOverflow { origin, .. } => origin,
        }
    }

    fn status_code(&self) -> StatusCode {
        match self {
            AppError::InvalidRequestHeader { .. } => StatusCode::BAD_REQUEST,
            AppError::SystemTimeError { .. } | AppError::TimestampOverflow { .. } => {
                StatusCode::INTERNAL_SERVER_ERROR
            }
        }
    }

    fn public_message(&self) -> (String, Option<&'static str>) {
        match self {
            AppError::InvalidRequestHeader { header, reason, .. } => {
                let is_missing = reason == "header is missing";
                let short = if is_missing {
                    format!("Missing mandatory header: {header}")
                } else {
                    format!("Invalid header: {header}")
                };
                let extra = match *header {
                    "x-client-platform" => Some(const_format_hint_platform()),
                    "x-client-os" => Some(const_format_hint_os()),
                    _ if is_missing => Some("A mandatory request header is missing"),
                    _ => Some("A mandatory request header is invalid"),
                };
                (short, extra)
            }
            AppError::SystemTimeError { .. } | AppError::TimestampOverflow { .. } => (
                "Internal Server Error".to_string(),
                Some("Could not determine server time"),
            ),
        }
    }

    fn debug_extra_message(&self) -> String {
        match self {
            AppError::InvalidRequestHeader { header, reason, .. } => {
                if reason == "header is missing" {
                    match *header {
                        "x-client-platform" => format!(
                            "Missing mandatory request header `{header}`: {}",
                            const_format_hint_platform()
                        ),
                        "x-client-os" => format!(
                            "Missing mandatory request header `{header}`: {}",
                            const_format_hint_os()
                        ),
                        _ => format!("Missing mandatory request header `{header}`: {reason}"),
                    }
                } else {
                    format!("Invalid request header `{header}`. {reason}")
                }
            }
            _ => self.to_string(),
        }
    }
}

const fn const_format_hint_platform() -> &'static str {
    "x-client-platform must be one of: web, android, apple, flutter, tauri, cli, docker"
}

const fn const_format_hint_os() -> &'static str {
    "x-client-os must be one of: android, ios, macos, windows, linux, browser"
}

/// Human-safe error summary returned inside [`ErrorBody`].
#[derive(Debug, Serialize, utoipa::ToSchema)]
#[serde(deny_unknown_fields)]
pub(crate) struct ErrorMessage {
    short: String,
    #[schema(required = true)]
    extra: Option<String>,
}

/// Structured JSON error payload returned by [`AppError::into_response`].
#[derive(Debug, Serialize, utoipa::ToSchema)]
#[serde(deny_unknown_fields)]
pub(crate) struct ErrorBody {
    #[schema(inline)]
    code: ErrorCode,
    message: ErrorMessage,
    #[schema(required = true)]
    request_id: Option<String>,
    #[schema(required = true)]
    origin: Option<&'static str>,
    #[schema(required = true)]
    repair_guide: Option<String>,
}

impl IntoResponse for AppError {
    fn into_response(self) -> Response {
        let status = self.status_code();
        let code = self.code();
        let origin = self.origin();
        let request_id = REQUEST_ID.try_with(|id| id.clone()).ok();

        if status.is_server_error() {
            tracing::error!(
                error_code = code.as_str(),
                origin = origin,
                request_id = request_id.as_deref().unwrap_or(UNKNOWN_REQUEST_HEADER),
                error = %self,
                "Server error"
            );
        } else {
            tracing::warn!(
                error_code = code.as_str(),
                origin = origin,
                request_id = request_id.as_deref().unwrap_or(UNKNOWN_REQUEST_HEADER),
                error = %self,
                "Client error"
            );
        }

        let (short, extra) = self.public_message();
        let message = ErrorMessage {
            short,
            extra: if cfg!(debug_assertions) {
                Some(self.debug_extra_message())
            } else {
                extra.map(str::to_string)
            },
        };

        let (origin_field, repair_guide) = if cfg!(debug_assertions) {
            (Some(origin), Some(code.repair_guide()))
        } else {
            (None, None)
        };

        let body = ErrorBody {
            code,
            message,
            request_id,
            origin: origin_field,
            repair_guide,
        };

        (status, Json(body)).into_response()
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use std::time::{Duration, SystemTime};

    #[tokio::test]
    async fn test_app_error_into_response() {
        let past = SystemTime::now() - Duration::from_secs(60);
        let now = SystemTime::now();
        let time_err = past.duration_since(now).unwrap_err();

        let app_err = AppError::SystemTimeError {
            source: time_err,
            origin: "test_origin",
        };

        let response = REQUEST_ID
            .scope("test-req-id".to_string(), async { app_err.into_response() })
            .await;
        assert_eq!(response.status(), StatusCode::INTERNAL_SERVER_ERROR);

        let body_bytes = http_body_util::BodyExt::collect(response.into_body())
            .await
            .unwrap()
            .to_bytes();

        let body: serde_json::Value = serde_json::from_slice(&body_bytes).unwrap();
        assert_eq!(body["code"], "SYSTEM_TIME_ERROR");
        assert_eq!(body["request_id"], "test-req-id");
        assert_eq!(body["origin"], "test_origin");
        assert_eq!(body["repair_guide"], "docs/errors.md#SYSTEM_TIME_ERROR");
        assert_eq!(body["message"]["short"], "Internal Server Error");
        assert!(
            body["message"]["extra"]
                .as_str()
                .unwrap()
                .contains("System time error")
        );
    }
}
