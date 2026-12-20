//! Rigix backend server library.
//!
//! Exposes tracing initialization, typed configuration ([`ServerConfig`]), client metadata enums
//! ([`ClientPlatform`], [`ClientOs`]), OpenAPI generation ([`openapi_spec`]), error types
//! ([`RigixError`]), the HTTP router ([`app`]), and the server runner ([`run`]).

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
