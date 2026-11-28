//! OpenAPI specification tests for the `/api/health` route.

use crate::{
    assert_json_response_ref, assert_schema_has_properties, assert_schema_required_fields,
    openapi_spec_json,
};

#[test]
fn openapi_spec_documents_health_route() {
    let spec = openapi_spec_json();

    assert_json_response_ref(spec, "/api/health", "get", "200", "HealthResponse");
    assert_schema_has_properties(spec, "HealthResponse", &["status", "timestamp"]);
    assert_schema_required_fields(spec, "HealthResponse", &["status", "timestamp"]);
}
