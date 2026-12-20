//! Integration test suite for the server's OpenAPI specification and on-disk export.
//!
//! Provides shared, composable assertion helpers for route and schema verification across
//! per-domain test modules (`headers`, `health`, `spec`, etc.).

mod headers;
mod health;
mod spec;

use std::sync::LazyLock;

static OPENAPI_SPEC: LazyLock<serde_json::Value> = LazyLock::new(|| {
    serde_json::to_value(server::openapi_spec()).expect("OpenAPI spec should serialize to JSON")
});

/// Returns a reference to the cached OpenAPI specification serialized as JSON.
pub(crate) fn openapi_spec_json() -> &'static serde_json::Value {
    &OPENAPI_SPEC
}

/// Asserts that `path` and `method` (case-insensitive) exist in `spec["paths"]` and
/// return the given HTTP `status_code` response object.
pub(crate) fn assert_operation_exists(
    spec: &serde_json::Value,
    path: &str,
    method: &str,
    status_code: &str,
) {
    let method_lower = method.to_ascii_lowercase();
    let operation = &spec["paths"][path][&method_lower];
    assert!(
        operation.is_object(),
        "Expected {method_lower} {path} operation in OpenAPI paths"
    );

    let response = &operation["responses"][status_code];
    assert!(
        response.is_object(),
        "Expected {status_code} response for {method_lower} {path}"
    );
}

/// Asserts that `method` `path` (case-insensitive) documents an `application/json` response
/// for `status_code` whose schema `$ref` points to `#/components/schemas/{schema_name}`.
pub(crate) fn assert_json_response_ref(
    spec: &serde_json::Value,
    path: &str,
    method: &str,
    status_code: &str,
    schema_name: &str,
) {
    assert_operation_exists(spec, path, method, status_code);

    let method_lower = method.to_ascii_lowercase();
    let schema_ref = &spec["paths"][path][&method_lower]["responses"][status_code]["content"]["application/json"]
        ["schema"]["$ref"];
    let expected_ref = format!("#/components/schemas/{schema_name}");

    assert_eq!(
        schema_ref.as_str(),
        Some(expected_ref.as_str()),
        "Expected {method_lower} {path} ({status_code}) to reference {expected_ref}"
    );
}

/// Asserts that `schema_name` exists under `components.schemas` and defines all `properties`.
pub(crate) fn assert_schema_has_properties(
    spec: &serde_json::Value,
    schema_name: &str,
    properties: &[&str],
) {
    assert!(
        !properties.is_empty(),
        "assert_schema_has_properties requires at least one property name"
    );

    let schema = &spec["components"]["schemas"][schema_name];
    assert!(
        schema.is_object(),
        "Expected {schema_name} schema in components.schemas"
    );

    for prop in properties {
        assert!(
            schema["properties"][prop].is_object(),
            "Expected property `{prop}` on {schema_name} schema"
        );
    }
}

/// Asserts that `schema_name` marks all `required_fields` as required in `components.schemas`.
pub(crate) fn assert_schema_required_fields(
    spec: &serde_json::Value,
    schema_name: &str,
    required_fields: &[&str],
) {
    let required = spec["components"]["schemas"][schema_name]["required"]
        .as_array()
        .unwrap_or_else(|| panic!("Expected `required` array on {schema_name} schema"));

    for field in required_fields {
        assert!(
            required.iter().any(|v| v.as_str() == Some(*field)),
            "Expected `{field}` to be required on {schema_name} schema"
        );
    }
}
