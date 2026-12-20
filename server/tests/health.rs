//! Integration tests for `/api/health` and request-id header validation.

use axum::{
    body::Body,
    http::{Request, StatusCode},
    response::Response,
};
use tower::ServiceExt;

/// Collects and parses an HTTP response body as JSON.
async fn read_json_body(response: Response) -> serde_json::Value {
    let body_bytes = http_body_util::BodyExt::collect(response.into_body())
        .await
        .unwrap()
        .to_bytes();
    serde_json::from_slice(&body_bytes).unwrap()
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
    let platforms = [
        "web", "android", "apple", "flutter", "tauri", "cli", "docker",
    ];
    let os_values = ["android", "ios", "macos", "windows", "linux", "browser"];

    for platform in platforms {
        let app = server::app();
        let response = app
            .oneshot(
                Request::builder()
                    .uri("/api/health")
                    .header("x-session-id", "sess-123")
                    .header("x-client-platform", platform)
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

    for os in os_values {
        let app = server::app();
        let response = app
            .oneshot(
                Request::builder()
                    .uri("/api/health")
                    .header("x-session-id", "sess-123")
                    .header("x-client-platform", "flutter")
                    .header("x-client-os", os)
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

        assert_eq!(
            response.status(),
            StatusCode::BAD_REQUEST,
            "expected x-client-platform `{invalid}` to be rejected"
        );
        let body = read_json_body(response).await;
        assert_eq!(body["code"], "INVALID_REQUEST_HEADER");
        let short = body["message"]["short"].as_str().unwrap_or("");
        let extra = body["message"]["extra"].as_str().unwrap_or("");
        assert_eq!(short, "Invalid header: x-client-platform");
        assert!(
            extra.starts_with("Invalid request header `x-client-platform`."),
            "expected platform-specific extra message, got: {extra}"
        );
        for valid in [
            "web", "android", "apple", "flutter", "tauri", "cli", "docker",
        ] {
            assert!(
                extra.contains(valid),
                "expected valid platform `{valid}` in error message, got: {extra}"
            );
        }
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
    assert_eq!(missing_response.status(), StatusCode::BAD_REQUEST);
    let missing_body = read_json_body(missing_response).await;
    assert_eq!(missing_body["code"], "INVALID_REQUEST_HEADER");
    assert_eq!(
        missing_body["message"]["short"].as_str(),
        Some("Missing mandatory header: x-client-os")
    );
    let missing_extra = missing_body["message"]["extra"].as_str().unwrap_or("");
    assert!(missing_extra.starts_with("Missing mandatory request header `x-client-os`:"));
    for valid in ["android", "ios", "macos", "windows", "linux", "browser"] {
        assert!(
            missing_extra.contains(valid),
            "expected valid OS `{valid}` in missing header error, got: {missing_extra}"
        );
    }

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
    assert_eq!(empty_response.status(), StatusCode::BAD_REQUEST);
    let empty_body = read_json_body(empty_response).await;
    assert_eq!(empty_body["code"], "INVALID_REQUEST_HEADER");
    assert_eq!(
        empty_body["message"]["short"].as_str(),
        Some("Invalid header: x-client-os")
    );
    let empty_extra = empty_body["message"]["extra"].as_str().unwrap_or("");
    for valid in ["android", "ios", "macos", "windows", "linux", "browser"] {
        assert!(
            empty_extra.contains(valid),
            "expected valid OS `{valid}` in empty header error, got: {empty_extra}"
        );
    }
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
    assert_eq!(missing_response.status(), StatusCode::BAD_REQUEST);
    let missing_body = read_json_body(missing_response).await;
    assert_eq!(missing_body["code"], "INVALID_REQUEST_HEADER");
    assert_eq!(
        missing_body["message"]["short"].as_str(),
        Some("Missing mandatory header: x-client-platform")
    );
    let missing_extra = missing_body["message"]["extra"].as_str().unwrap_or("");
    for valid in [
        "web", "android", "apple", "flutter", "tauri", "cli", "docker",
    ] {
        assert!(
            missing_extra.contains(valid),
            "expected valid platform `{valid}` in missing header error, got: {missing_extra}"
        );
    }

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
    assert_eq!(empty_response.status(), StatusCode::BAD_REQUEST);
    let empty_body = read_json_body(empty_response).await;
    assert_eq!(empty_body["code"], "INVALID_REQUEST_HEADER");
    assert_eq!(
        empty_body["message"]["short"].as_str(),
        Some("Invalid header: x-client-platform")
    );
    let empty_extra = empty_body["message"]["extra"].as_str().unwrap_or("");
    for valid in [
        "web", "android", "apple", "flutter", "tauri", "cli", "docker",
    ] {
        assert!(
            empty_extra.contains(valid),
            "expected valid platform `{valid}` in empty header error, got: {empty_extra}"
        );
    }
}

#[tokio::test]
async fn test_health_endpoint_rejects_invalid_client_os_with_valid_values() {
    for invalid in ["unknown", "ipados", "beos"] {
        let app = server::app();

        let response: Response = app
            .oneshot(
                Request::builder()
                    .uri("/api/health")
                    .header("x-session-id", "sess-123")
                    .header("x-client-platform", "flutter")
                    .header("x-client-os", invalid)
                    .header("x-client-version", "0.1.0")
                    .body(Body::empty())
                    .unwrap(),
            )
            .await
            .unwrap();

        assert_eq!(
            response.status(),
            StatusCode::BAD_REQUEST,
            "expected x-client-os `{invalid}` to be rejected"
        );
        let body = read_json_body(response).await;
        assert_eq!(body["code"], "INVALID_REQUEST_HEADER");
        let short = body["message"]["short"].as_str().unwrap_or("");
        let extra = body["message"]["extra"].as_str().unwrap_or("");
        assert_eq!(short, "Invalid header: x-client-os");
        assert!(
            extra.starts_with("Invalid request header `x-client-os`."),
            "expected OS-specific extra message, got: {extra}"
        );
        for valid in ["android", "ios", "macos", "windows", "linux", "browser"] {
            assert!(
                extra.contains(valid),
                "expected valid OS `{valid}` in error message, got: {extra}"
            );
        }
    }
}
