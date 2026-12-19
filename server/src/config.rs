//! Typed server startup configuration parsed from environment variables.

use std::env::VarError;
use std::net::{IpAddr, SocketAddr};

use thiserror::Error;

use crate::app::LogFormat;

/// Errors returned when resolving [`ServerConfig`] from environment variables.
#[derive(Debug, Error)]
pub enum ConfigError {
    /// An environment variable contained non-UTF-8 data.
    #[error("Environment variable `{name}` is not valid UTF-8")]
    NonUnicodeVar {
        /// Environment variable name.
        name: &'static str,
    },
    /// `HOST` could not be parsed as an IP address.
    #[error("Invalid HOST `{value}`: {source}")]
    InvalidHost {
        /// Raw `HOST` value.
        value: String,
        /// Underlying IP address parse error.
        #[source]
        source: std::net::AddrParseError,
    },
    /// `PORT` could not be parsed as a TCP port number.
    #[error("Invalid PORT `{value}`: {source}")]
    InvalidPort {
        /// Raw `PORT` value.
        value: String,
        /// Underlying integer parse error.
        #[source]
        source: std::num::ParseIntError,
    },
    /// `LOG_FORMAT` was neither `pretty` nor `json`.
    #[error("{reason}")]
    InvalidLogFormat {
        /// Validation failure message.
        reason: String,
    },
}

fn read_optional_env(name: &'static str) -> Result<Option<String>, ConfigError> {
    match std::env::var(name) {
        Ok(val) => Ok(Some(val)),
        Err(VarError::NotPresent) => Ok(None),
        Err(VarError::NotUnicode(_)) => Err(ConfigError::NonUnicodeVar { name }),
    }
}

/// Startup configuration for the Rigix HTTP server.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct ServerConfig {
    /// Socket address to bind the HTTP listener to.
    pub addr: SocketAddr,
    /// Output format for `tracing` logs.
    pub log_format: LogFormat,
    /// Default `tracing` filter directive when `RUST_LOG` is unset.
    pub default_log_filter: String,
}

impl ServerConfig {
    /// Parses [`ServerConfig`] from environment variables, failing fast on invalid values.
    ///
    /// # Errors
    ///
    /// Returns a [`ConfigError`] if `HOST`, `PORT`, or `LOG_FORMAT` is non-UTF-8 or fails validation.
    pub fn from_env() -> Result<Self, ConfigError> {
        let host: IpAddr = match read_optional_env("HOST")? {
            Some(value) => value
                .parse()
                .map_err(|source| ConfigError::InvalidHost { value, source })?,
            None => IpAddr::from([0, 0, 0, 0]),
        };

        let port: u16 = match read_optional_env("PORT")? {
            Some(value) => value
                .parse()
                .map_err(|source| ConfigError::InvalidPort { value, source })?,
            None => 8977,
        };

        let log_format = match read_optional_env("LOG_FORMAT")? {
            Some(value) => value
                .parse::<LogFormat>()
                .map_err(|reason| ConfigError::InvalidLogFormat { reason })?,
            None if cfg!(debug_assertions) => LogFormat::Pretty,
            None => LogFormat::Json,
        };

        Ok(Self {
            addr: SocketAddr::new(host, port),
            log_format,
            default_log_filter: "info,tower_http=debug".to_string(),
        })
    }
}
