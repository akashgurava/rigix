//! Exports the server's OpenAPI specification to `docs/specs/openapi.json`.

use std::fs;
use std::path::Path;

// CLI tool intentionally writes the exported file path to stdout.
#[allow(clippy::print_stdout)]
fn main() -> Result<(), Box<dyn std::error::Error>> {
    let manifest_dir = Path::new(env!("CARGO_MANIFEST_DIR"));
    let workspace_root = manifest_dir
        .parent()
        .ok_or("server crate should reside under workspace root")?;
    let output_path = workspace_root.join("docs/specs/openapi.json");

    if let Some(parent) = output_path.parent() {
        fs::create_dir_all(parent)?;
    }

    let json = serde_json::to_string_pretty(&server::openapi_spec())?;
    fs::write(&output_path, format!("{json}\n"))?;

    println!("Exported OpenAPI spec to {}", output_path.display());
    Ok(())
}
