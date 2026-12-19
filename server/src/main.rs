//! Binary entrypoint for the Rigix server.

use server::ServerConfig;

#[tokio::main]
async fn main() -> Result<(), Box<dyn std::error::Error>> {
    let config = ServerConfig::from_env()?;
    server::init_tracing(&config.default_log_filter, config.log_format);
    server::run(config.addr).await?;
    Ok(())
}
