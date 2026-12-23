//! Integration tests for `/api/health` and mandatory request header validation.

use axum::{
    body::Body,
    http::{HeaderValue, Request, StatusCode},
    response::Response,
};
use tower::ServiceExt;

/// Canonical `x-client-platform` values accepted by `/api/health`.
const PLATFORMS: &[&str] = &["web", "android", "apple", "cli", "docker"];

/// Canonical `x-client-os` values accepted by `/api/health`.
const OS_VALUES: &[&str] = &["android", "ios", "macos", "windows", "linux", "browser"];

/// Collects and parses an HTTP response body as JSON.
async fn read_json_body(response: Response) -> serde_json::Value {
    let body_bytes = http_body_util::BodyExt::collect(response.into_body())
        .await
        .unwrap()
        .to_bytes();
    serde_json::from_slice(&body_bytes).unwrap()
}

/// Asserts a `400 INVALID_REQUEST_HEADER` response with expected `short`, `extra` prefix, and valid values in `extra`.
async fn assert_invalid_header_response(
    response: Response,
    expected_short: &str,
    expected_extra_prefix: &str,
    valid_values: &[&str],
) {
    assert_eq!(response.status(), StatusCode::BAD_REQUEST);
    let body = read_json_body(response).await;
    assert_eq!(body["code"], "INVALID_REQUEST_HEADER");
    assert_eq!(body["message"]["short"].as_str(), Some(expected_short));
    let extra = body["message"]["extra"].as_str().unwrap_or("");
    assert!(
        extra.starts_with(expected_extra_prefix),
        "expected extra starting with `{expected_extra_prefix}`, got: {extra}"
    );
    for valid in valid_values {
        assert!(
            extra.contains(valid),
            "expected valid value `{valid}` in error message, got: {extra}"
        );
    }
}

#[tokio::test]
async fn test_health_endpoint() {
    let app = server::app();

    let response: Response = app
        .oneshot(
            Request::builder()
                .uri("/api/health")
                .header("x-session-id", "sess-123")
                .header("x-client-platform", "web")
                .header("x-client-os", "browser")
                .header("x-client-version", "0.1.0")
                .body(Body::empty())
                .unwrap(),
        )
        .await
        .unwrap();

    assert_eq!(response.status(), StatusCode::OK);
    assert!(response.headers().contains_key("x-request-id"));

    let body = read_json_body(response).await;
    assert_eq!(body["status"], "ok");
    assert!(body["timestamp"].is_number());
    assert!(body["timestamp"].as_i64().unwrap() > 0);
}

#[tokio::test]
async fn test_health_endpoint_accepts_all_canonical_platform_and_os_values() {
    for platform in PLATFORMS {
        let app = server::app();
        let response = app
            .oneshot(
                Request::builder()
                    .uri("/api/health")
                    .header("x-session-id", "sess-123")
                    .header("x-client-platform", *platform)
                    .header("x-client-os", "linux")
                    .header("x-client-version", "0.1.0")
                    .body(Body::empty())
                    .unwrap(),
            )
            .await
            .unwrap();

        assert_eq!(
            response.status(),
            StatusCode::OK,
            "expected x-client-platform `{platform}` to be accepted"
        );
    }

    for os in OS_VALUES {
        let app = server::app();
        let response = app
            .oneshot(
                Request::builder()
                    .uri("/api/health")
                    .header("x-session-id", "sess-123")
                    .header("x-client-platform", "web")
                    .header("x-client-os", *os)
                    .header("x-client-version", "0.1.0")
                    .body(Body::empty())
                    .unwrap(),
            )
            .await
            .unwrap();

        assert_eq!(
            response.status(),
            StatusCode::OK,
            "expected x-client-os `{os}` to be accepted"
        );
    }
}

#[tokio::test]
async fn test_health_endpoint_propagates_request_id() {
    let app = server::app();
    let custom_id = "test-req-id-123";

    let response: Response = app
        .oneshot(
            Request::builder()
                .uri("/api/health")
                .header("x-request-id", custom_id)
                .header("x-session-id", "sess-123")
                .header("x-client-platform", "web")
                .header("x-client-os", "browser")
                .header("x-client-version", "0.1.0")
                .body(Body::empty())
                .unwrap(),
        )
        .await
        .unwrap();

    assert_eq!(response.status(), StatusCode::OK);
    assert_eq!(response.headers().get("x-request-id").unwrap(), custom_id);
}

#[tokio::test]
async fn test_health_endpoint_rejects_missing_mandatory_headers() {
    let app = server::app();

    let response: Response = app
        .oneshot(
            Request::builder()
                .uri("/api/health")
                .body(Body::empty())
                .unwrap(),
        )
        .await
        .unwrap();

    assert_eq!(response.status(), StatusCode::BAD_REQUEST);
}

#[tokio::test]
async fn test_health_endpoint_rejects_empty_mandatory_header() {
    let app = server::app();

    let response: Response = app
        .oneshot(
            Request::builder()
                .uri("/api/health")
                .header("x-session-id", "")
                .header("x-client-platform", "web")
                .header("x-client-os", "browser")
                .header("x-client-version", "0.1.0")
                .body(Body::empty())
                .unwrap(),
        )
        .await
        .unwrap();

    assert_eq!(response.status(), StatusCode::BAD_REQUEST);
}

/// Verifies `/api/health` rejects invalid `x-client-platform` values and lists valid values.
#[tokio::test]
async fn test_health_endpoint_rejects_invalid_client_platform_with_valid_values() {
    for invalid in ["unknown-platform", "desktop", "ios"] {
        let app = server::app();

        let response: Response = app
            .oneshot(
                Request::builder()
                    .uri("/api/health")
                    .header("x-session-id", "sess-123")
                    .header("x-client-platform", invalid)
                    .header("x-client-os", "linux")
                    .header("x-client-version", "0.1.0")
                    .body(Body::empty())
                    .unwrap(),
            )
            .await
            .unwrap();

        assert_invalid_header_response(
            response,
            "Invalid header: x-client-platform",
            "Invalid request header `x-client-platform`.",
            PLATFORMS,
        )
        .await;
    }
}

#[tokio::test]
async fn test_health_endpoint_rejects_missing_or_empty_client_os() {
    let missing_response = server::app()
        .oneshot(
            Request::builder()
                .uri("/api/health")
                .header("x-session-id", "sess-123")
                .header("x-client-platform", "web")
                .header("x-client-version", "0.1.0")
                .body(Body::empty())
                .unwrap(),
        )
        .await
        .unwrap();
    assert_invalid_header_response(
        missing_response,
        "Missing mandatory header: x-client-os",
        "Missing mandatory request header `x-client-os`:",
        OS_VALUES,
    )
    .await;

    let empty_response = server::app()
        .oneshot(
            Request::builder()
                .uri("/api/health")
                .header("x-session-id", "sess-123")
                .header("x-client-platform", "web")
                .header("x-client-os", "")
                .header("x-client-version", "0.1.0")
                .body(Body::empty())
                .unwrap(),
        )
        .await
        .unwrap();
    assert_invalid_header_response(
        empty_response,
        "Invalid header: x-client-os",
        "Invalid request header `x-client-os`.",
        OS_VALUES,
    )
    .await;
}

#[tokio::test]
async fn test_health_endpoint_rejects_missing_or_empty_client_platform() {
    let missing_response = server::app()
        .oneshot(
            Request::builder()
                .uri("/api/health")
                .header("x-session-id", "sess-123")
                .header("x-client-os", "linux")
                .header("x-client-version", "0.1.0")
                .body(Body::empty())
                .unwrap(),
        )
        .await
        .unwrap();
    assert_invalid_header_response(
        missing_response,
        "Missing mandatory header: x-client-platform",
        "Missing mandatory request header `x-client-platform`:",
        PLATFORMS,
    )
    .await;

    let empty_response = server::app()
        .oneshot(
            Request::builder()
                .uri("/api/health")
                .header("x-session-id", "sess-123")
                .header("x-client-platform", "")
                .header("x-client-os", "linux")
                .header("x-client-version", "0.1.0")
                .body(Body::empty())
                .unwrap(),
        )
        .await
        .unwrap();
    assert_invalid_header_response(
        empty_response,
        "Invalid header: x-client-platform",
        "Invalid request header `x-client-platform`.",
        PLATFORMS,
    )
    .await;
}

#[tokio::test]
async fn test_health_endpoint_rejects_invalid_client_os_with_valid_values() {
    for invalid in ["unknown", "ipados", "beos", "iOS", "   "] {
        let app = server::app();

        let response: Response = app
            .oneshot(
                Request::builder()
                    .uri("/api/health")
                    .header("x-session-id", "sess-123")
                    .header("x-client-platform", "web")
                    .header("x-client-os", invalid)
                    .header("x-client-version", "0.1.0")
                    .body(Body::empty())
                    .unwrap(),
            )
            .await
            .unwrap();

        assert_invalid_header_response(
            response,
            "Invalid header: x-client-os",
            "Invalid request header `x-client-os`.",
            OS_VALUES,
        )
        .await;
    }
}

#[tokio::test]
async fn test_health_endpoint_rejects_non_ascii_and_wrong_case_platform() {
    let non_ascii_response = server::app()
        .oneshot(
            Request::builder()
                .uri("/api/health")
                .header("x-session-id", "sess-123")
                .header(
                    "x-client-platform",
                    HeaderValue::from_bytes(b"\xff").unwrap(),
                )
                .header("x-client-os", "linux")
                .header("x-client-version", "0.1.0")
                .body(Body::empty())
                .unwrap(),
        )
        .await
        .unwrap();
    assert_invalid_header_response(
        non_ascii_response,
        "Invalid header: x-client-platform",
        "Invalid request header `x-client-platform`.",
        PLATFORMS,
    )
    .await;

    for invalid in ["WEB", "Web", "   "] {
        let response = server::app()
            .oneshot(
                Request::builder()
                    .uri("/api/health")
                    .header("x-session-id", "sess-123")
                    .header("x-client-platform", invalid)
                    .header("x-client-os", "linux")
                    .header("x-client-version", "0.1.0")
                    .body(Body::empty())
                    .unwrap(),
            )
            .await
            .unwrap();
        assert_invalid_header_response(
            response,
            "Invalid header: x-client-platform",
            "Invalid request header `x-client-platform`.",
            PLATFORMS,
        )
        .await;
    }
}
