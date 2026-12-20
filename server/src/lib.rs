//! Rigix backend server library.
//!
//! Exposes the tracing initializer, HTTP router, and server runner for the binary entrypoint.

mod app;
mod config;
mod error;
mod handlers;
mod openapi;
mod response;
mod router;
mod static_assets;
mod types;

pub use app::{
    ClientOs, ClientPlatform, LogFormat, ParseClientOsError, ParseClientPlatformError,
    ParseLogFormatError, init_tracing, run,
};
pub use config::{ConfigError, ServerConfig};
pub use error::RigixError;
pub use openapi::openapi_spec;
pub use router::app;
