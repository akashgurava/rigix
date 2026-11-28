//! Rigix backend server library.
//!
//! Exposes the tracing initializer, HTTP router, and server runner for the binary entrypoint.

mod app;
mod error;
mod handlers;
mod openapi;
mod response;
mod router;

pub use app::{init_tracing, run, LogFormat};
pub use openapi::openapi_spec;
pub use router::app;
