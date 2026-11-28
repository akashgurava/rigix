//! Typed server startup configuration parsed from environment variables.

use std::net::{IpAddr, SocketAddr};

use crate::app::LogFormat;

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
    pub fn from_env() -> Result<Self, Box<dyn std::error::Error>> {
        let host: IpAddr = match std::env::var("HOST") {
            Ok(val) => val.parse()?,
            Err(_) => IpAddr::from([0, 0, 0, 0]),
        };

        let port: u16 = match std::env::var("PORT") {
            Ok(val) => val.parse()?,
            Err(_) => 8977,
        };

        let log_format = match std::env::var("LOG_FORMAT") {
            Ok(val) => val.parse::<LogFormat>()?,
            Err(_) if cfg!(debug_assertions) => LogFormat::Pretty,
            Err(_) => LogFormat::Json,
        };

        Ok(Self {
            addr: SocketAddr::new(host, port),
            log_format,
            default_log_filter: "info,tower_http=debug".to_string(),
        })
    }
}
