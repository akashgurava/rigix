//! Verifies that `docs/specs/openapi.json` on disk matches the server's generated OpenAPI spec.

use std::fs;
use std::path::Path;

use crate::openapi_spec_json;

#[test]
fn openapi_json_on_disk_matches_server_spec() {
    let manifest_dir = Path::new(env!("CARGO_MANIFEST_DIR"));
    let workspace_root = manifest_dir
        .parent()
        .expect("server crate should reside under workspace root");
    let spec_path = workspace_root.join("docs/specs/openapi.json");

    let on_disk_raw = fs::read_to_string(&spec_path).unwrap_or_else(|err| {
        panic!(
            "Failed to read {}: {err}. Run `cargo run --bin export-openapi` to generate it.",
            spec_path.display()
        )
    });

    let on_disk: serde_json::Value = serde_json::from_str(&on_disk_raw)
        .expect("docs/specs/openapi.json must be valid JSON");

    assert_eq!(
        &on_disk,
        openapi_spec_json(),
        "docs/specs/openapi.json is out of date. Run `cargo run --bin export-openapi` to regenerate it."
    );
}
