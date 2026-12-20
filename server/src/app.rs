//! Server lifecycle, tracing initialization, and request-scoped correlation state.

use std::net::SocketAddr;

use axum::http::HeaderName;
use serde::Serialize;
use thiserror::Error;
use tracing::info;
use tracing_subscriber::{EnvFilter, layer::SubscriberExt, util::SubscriberInitExt};

use crate::router::app;

/// HTTP header name used to propagate request correlation IDs.
pub(crate) static X_REQUEST_ID: HeaderName = HeaderName::from_static("x-request-id");

/// HTTP header name used to group requests from a single client session.
pub(crate) static X_SESSION_ID: HeaderName = HeaderName::from_static("x-session-id");

/// HTTP header name identifying the client platform/shell (e.g., `web`, `android`, `apple`, `flutter`, `tauri`, `cli`, `docker`).
pub(crate) static X_CLIENT_PLATFORM: HeaderName = HeaderName::from_static("x-client-platform");

/// HTTP header name identifying the host operating system (e.g., `android`, `ios`, `macos`, `windows`, `linux`, `browser`).
pub(crate) static X_CLIENT_OS: HeaderName = HeaderName::from_static("x-client-os");

/// HTTP header name identifying the client build/version.
pub(crate) static X_CLIENT_VERSION: HeaderName = HeaderName::from_static("x-client-version");

/// HTTP header name used to deduplicate retried mutating requests.
pub(crate) static X_IDEMPOTENCY_KEY: HeaderName = HeaderName::from_static("x-idempotency-key");

/// Fallback header value used when an expected request header is absent or non-ASCII.
pub(crate) const UNKNOWN_REQUEST_HEADER: &str = "unknown";

/// Allowed-values hint sentence for invalid or missing `x-client-platform` headers.
pub(crate) const PLATFORM_HEADER_HINT: &str =
    "x-client-platform must be one of: web, android, apple, flutter, tauri, cli, docker";

/// Allowed-values hint sentence for invalid or missing `x-client-os` headers.
pub(crate) const OS_HEADER_HINT: &str =
    "x-client-os must be one of: android, ios, macos, windows, linux, browser";

/// Mandatory client metadata headers validated on `/api/*` routes.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub(crate) enum MandatoryHeader {
    /// Client session identifier (`x-session-id`).
    SessionId,
    /// Client platform/shell identifier (`x-client-platform`).
    ClientPlatform,
    /// Host operating system identifier (`x-client-os`).
    ClientOs,
    /// Client build/version string (`x-client-version`).
    ClientVersion,
}

impl MandatoryHeader {
    /// Returns the lowercase HTTP header name string.
    pub(crate) const fn as_str(self) -> &'static str {
        match self {
            Self::SessionId => "x-session-id",
            Self::ClientPlatform => "x-client-platform",
            Self::ClientOs => "x-client-os",
            Self::ClientVersion => "x-client-version",
        }
    }

    /// Returns the corresponding [`HeaderName`] static reference.
    pub(crate) fn header_name(self) -> &'static HeaderName {
        match self {
            Self::SessionId => &X_SESSION_ID,
            Self::ClientPlatform => &X_CLIENT_PLATFORM,
            Self::ClientOs => &X_CLIENT_OS,
            Self::ClientVersion => &X_CLIENT_VERSION,
        }
    }

    /// Returns the allowed-values hint sentence for enum-backed headers, if any.
    pub(crate) const fn hint(self) -> Option<&'static str> {
        match self {
            Self::ClientPlatform => Some(PLATFORM_HEADER_HINT),
            Self::ClientOs => Some(OS_HEADER_HINT),
            Self::SessionId | Self::ClientVersion => None,
        }
    }
}

impl std::fmt::Display for MandatoryHeader {
    /// Formats this mandatory header as its lowercase HTTP header name.
    fn fmt(&self, f: &mut std::fmt::Formatter<'_>) -> std::fmt::Result {
        f.write_str(self.as_str())
    }
}

/// Maximum number of characters echoed for an invalid caller-supplied header value.
const MAX_ECHOED_HEADER_LEN: usize = 64;

/// Truncates a caller-supplied header value for safe inclusion in debug errors and logs.
fn truncate_header_value(value: &str) -> String {
    let mut chars = value.chars();
    let truncated: String = chars.by_ref().take(MAX_ECHOED_HEADER_LEN).collect();
    if chars.next().is_some() {
        format!("{truncated}...")
    } else {
        truncated
    }
}

/// Supported client platforms identifying callers in `x-client-platform`.
#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, utoipa::ToSchema)]
#[serde(rename_all = "lowercase")]
pub enum ClientPlatform {
    /// Browser web client (`ui/web`).
    Web,
    /// Native Android Kotlin/Compose client (`ui/android`).
    Android,
    /// Native Apple Swift/SwiftUI client (`ui/apple`).
    Apple,
    /// Cross-platform Flutter client (`ui/flutter`).
    Flutter,
    /// Cross-platform Tauri client (`ui/tauri`).
    Tauri,
    /// Command-line interface client.
    Cli,
    /// Docker container healthcheck or automation caller.
    Docker,
}

/// Error returned when parsing [`ClientPlatform`] from a header string fails.
#[derive(Debug, Error, Clone, PartialEq, Eq)]
#[error("Unsupported x-client-platform `{value}`; {PLATFORM_HEADER_HINT}")]
pub struct ParseClientPlatformError {
    value: String,
}

impl std::str::FromStr for ClientPlatform {
    type Err = ParseClientPlatformError;

    fn from_str(s: &str) -> Result<Self, Self::Err> {
        match s.to_ascii_lowercase().as_str() {
            "web" => Ok(Self::Web),
            "android" => Ok(Self::Android),
            "apple" => Ok(Self::Apple),
            "flutter" => Ok(Self::Flutter),
            "tauri" => Ok(Self::Tauri),
            "cli" => Ok(Self::Cli),
            "docker" => Ok(Self::Docker),
            _ => Err(ParseClientPlatformError {
                value: truncate_header_value(s),
            }),
        }
    }
}

/// Supported host operating systems identifying callers in `x-client-os`.
#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, utoipa::ToSchema)]
#[serde(rename_all = "lowercase")]
pub enum ClientOs {
    /// Android OS (phones, tablets, emulators).
    Android,
    /// Apple iOS (includes iPadOS).
    Ios,
    /// Apple macOS desktop.
    Macos,
    /// Microsoft Windows desktop.
    Windows,
    /// Linux desktop, server, or container host.
    Linux,
    /// Web browser runtime environment.
    Browser,
}

/// Error returned when parsing [`ClientOs`] from a header string fails.
#[derive(Debug, Error, Clone, PartialEq, Eq)]
#[error("Unsupported x-client-os `{value}`; {OS_HEADER_HINT}")]
pub struct ParseClientOsError {
    value: String,
}

impl std::str::FromStr for ClientOs {
    type Err = ParseClientOsError;

    fn from_str(s: &str) -> Result<Self, Self::Err> {
        match s.to_ascii_lowercase().as_str() {
            "android" => Ok(Self::Android),
            "ios" => Ok(Self::Ios),
            "macos" => Ok(Self::Macos),
            "windows" => Ok(Self::Windows),
            "linux" => Ok(Self::Linux),
            "browser" => Ok(Self::Browser),
            _ => Err(ParseClientOsError {
                value: truncate_header_value(s),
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
