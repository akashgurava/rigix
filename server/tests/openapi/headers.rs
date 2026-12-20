//! OpenAPI specification tests for mandatory client platform and OS header enums.

use crate::openapi_spec_json;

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
        vec![
            "web", "android", "apple", "flutter", "tauri", "cli", "docker"
        ]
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
}
