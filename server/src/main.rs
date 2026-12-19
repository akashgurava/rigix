//! Binary entrypoint for the Rigix server.

use server::{RigixError, ServerConfig};

#[tokio::main]
async fn main() -> Result<(), RigixError> {
    let config = ServerConfig::from_env()?;
    server::init_tracing(&config.default_log_filter, config.log_format);
    server::run(config.addr).await?;
    Ok(())
}
