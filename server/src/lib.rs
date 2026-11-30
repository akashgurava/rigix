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

pub use app::{init_tracing, run, ClientPlatform, LogFormat};
pub use config::ServerConfig;
pub use openapi::openapi_spec;
pub use router::app;
