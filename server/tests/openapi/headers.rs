//! OpenAPI specification tests for mandatory client platform and OS header enums.

use crate::openapi_spec_json;

/// Verifies the exported OpenAPI schema lists canonical `ClientPlatform` and `ClientOs` enum values.
#[test]
fn openapi_spec_exports_client_platform_and_os_enums() {
    let spec = openapi_spec_json();

    let platform_enum = spec["components"]["schemas"]["ClientPlatform"]["enum"]
        .as_array()
        .expect("Expected components.schemas.ClientPlatform.enum array");
    let platform_values: Vec<&str> = platform_enum
        .iter()
        .map(|v| v.as_str().expect("Expected string enum value"))
        .collect();
    assert_eq!(
        platform_values,
        vec!["web", "android", "apple", "cli", "docker"]
    );

    let os_enum = spec["components"]["schemas"]["ClientOs"]["enum"]
        .as_array()
        .expect("Expected components.schemas.ClientOs.enum array");
    let os_values: Vec<&str> = os_enum
        .iter()
        .map(|v| v.as_str().expect("Expected string enum value"))
        .collect();
    assert_eq!(
        os_values,
        vec!["android", "ios", "macos", "windows", "linux", "browser"]
    );
    assert!(
        !os_values.contains(&"unknown"),
        "ClientOs must not include `unknown`"
    );
    assert!(
        !os_values.contains(&"ipados"),
        "ClientOs must collapse `ipados` into `ios`"
    );

    let params = spec["paths"]["/api/health"]["get"]["parameters"]
        .as_array()
        .expect("Expected GET /api/health parameters array");

    for (name, expected_ref) in [
        ("x-session-id", None),
        (
            "x-client-platform",
            Some("#/components/schemas/ClientPlatform"),
        ),
        ("x-client-os", Some("#/components/schemas/ClientOs")),
        ("x-client-version", None),
    ] {
        let param = params
            .iter()
            .find(|p| p["name"].as_str() == Some(name) && p["in"].as_str() == Some("header"))
            .unwrap_or_else(|| panic!("Expected header parameter `{name}` on GET /api/health"));
        assert_eq!(
            param["required"].as_bool(),
            Some(true),
            "Expected header parameter `{name}` to be required"
        );
        if let Some(schema_ref) = expected_ref {
            assert_eq!(
                param["schema"]["$ref"].as_str(),
                Some(schema_ref),
                "Expected `{name}` schema to reference {schema_ref}"
            );
        }
    }
}
