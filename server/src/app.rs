//! Server lifecycle, tracing initialization, and request-scoped correlation state.

use std::net::SocketAddr;

use axum::http::HeaderName;
use thiserror::Error;
use tracing::info;
use tracing_subscriber::{EnvFilter, layer::SubscriberExt, util::SubscriberInitExt};

use crate::router::app;

/// HTTP header name used to propagate request correlation IDs.
pub(crate) static X_REQUEST_ID: HeaderName = HeaderName::from_static("x-request-id");

/// HTTP header name used to group requests from a single client session.
pub(crate) static X_SESSION_ID: HeaderName = HeaderName::from_static("x-session-id");

/// HTTP header name identifying the client platform (e.g., `web`, `desktop`, `ios`, `android`).
pub(crate) static X_CLIENT_PLATFORM: HeaderName = HeaderName::from_static("x-client-platform");

/// HTTP header name identifying the client build/version.
pub(crate) static X_CLIENT_VERSION: HeaderName = HeaderName::from_static("x-client-version");

/// HTTP header name used to deduplicate retried mutating requests.
pub(crate) static X_IDEMPOTENCY_KEY: HeaderName = HeaderName::from_static("x-idempotency-key");

/// Fallback header value used when an expected request header is absent or non-ASCII.
pub(crate) const UNKNOWN_REQUEST_HEADER: &str = "unknown";

/// Supported client platforms identifying callers in `x-client-platform`.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum ClientPlatform {
    /// Browser web client.
    Web,
    /// Desktop application client.
    Desktop,
    /// iOS mobile client.
    Ios,
    /// Android mobile client.
    Android,
    /// Command-line interface client.
    Cli,
    /// Docker container healthcheck or CLI client.
    Docker,
}

/// Error returned when parsing [`ClientPlatform`] from a header string fails.
#[derive(Debug, Error, Clone, PartialEq, Eq)]
#[error(
    "Unsupported x-client-platform `{value}`; expected one of: web, desktop, ios, android, cli, docker"
)]
pub struct ParseClientPlatformError {
    value: String,
}

impl std::str::FromStr for ClientPlatform {
    type Err = ParseClientPlatformError;

    fn from_str(s: &str) -> Result<Self, Self::Err> {
        match s.to_ascii_lowercase().as_str() {
            "web" => Ok(Self::Web),
            "desktop" => Ok(Self::Desktop),
            "ios" => Ok(Self::Ios),
            "android" => Ok(Self::Android),
            "cli" => Ok(Self::Cli),
            "docker" => Ok(Self::Docker),
            _ => Err(ParseClientPlatformError {
                value: s.to_string(),
            }),
        }
    }
}

/// Supported output formats for `tracing` logs.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum LogFormat {
    /// Human-readable colored terminal logs.
    Pretty,
    /// Structured JSON-lines logs.
    Json,
}

/// Error returned when parsing [`LogFormat`] from `LOG_FORMAT` fails.
#[derive(Debug, Error, Clone, PartialEq, Eq)]
#[error("Unsupported LOG_FORMAT `{value}`; expected `pretty` or `json`")]
pub struct ParseLogFormatError {
    value: String,
}

impl std::str::FromStr for LogFormat {
    type Err = ParseLogFormatError;

    fn from_str(s: &str) -> Result<Self, Self::Err> {
        if s.eq_ignore_ascii_case("json") {
            Ok(Self::Json)
        } else if s.eq_ignore_ascii_case("pretty") {
            Ok(Self::Pretty)
        } else {
            Err(ParseLogFormatError {
                value: s.to_string(),
            })
        }
    }
}

tokio::task_local! {
    /// Task-local storage holding the active request's correlation ID.
    pub(crate) static REQUEST_ID: String;
}

/// Initializes the global `tracing` subscriber with an environment filter and [`LogFormat`].
pub fn init_tracing(default_filter: &str, log_format: LogFormat) {
    // Fall back to `default_filter` if `RUST_LOG` is unset or contains an invalid directive.
    let env_filter =
        EnvFilter::try_from_default_env().unwrap_or_else(|_| EnvFilter::new(default_filter));

    let registry = tracing_subscriber::registry().with(env_filter);

    match log_format {
        LogFormat::Json => registry
            .with(tracing_subscriber::fmt::layer().json())
            .init(),
        LogFormat::Pretty => registry
            .with(tracing_subscriber::fmt::layer().pretty())
            .init(),
    }
}

/// Binds a TCP listener to `addr` and serves the Axum application.
///
/// # Errors
///
/// Returns a [`std::io::Error`] if binding the TCP listener or serving the application fails.
pub async fn run(addr: SocketAddr) -> Result<(), std::io::Error> {
    info!(
        origin = "SERVER.LIFECYCLE.RUN",
        "Starting server on {}", addr
    );

    let listener = tokio::net::TcpListener::bind(addr).await?;
    axum::serve(listener, app()).await?;

    Ok(())
}
