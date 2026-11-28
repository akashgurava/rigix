//! Binary entrypoint for the Rigix server.

use std::net::SocketAddr;

use server::LogFormat;

#[tokio::main]
async fn main() -> Result<(), Box<dyn std::error::Error>> {
    let default_filter = "info,tower_http=debug";
    let log_format = match std::env::var("LOG_FORMAT") {
        Ok(val) => val.parse::<LogFormat>()?,
        Err(_) if cfg!(debug_assertions) => LogFormat::Pretty,
        Err(_) => LogFormat::Json,
    };

    server::init_tracing(default_filter, log_format);

    let addr = SocketAddr::from(([0, 0, 0, 0], 8977));
    server::run(addr).await
}
