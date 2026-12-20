//! Integration tests for embedded static asset serving and SPA fallback.

use axum::{
    body::Body,
    http::{Request, StatusCode},
    response::Response,
};
use tower::ServiceExt;

#[tokio::test]
async fn test_root_serves_embedded_index_html() {
    let app = server::app();

    let response: Response = app
        .oneshot(Request::builder().uri("/").body(Body::empty()).unwrap())
        .await
        .unwrap();

    assert_eq!(response.status(), StatusCode::OK);
    let content_type = response
        .headers()
        .get("content-type")
        .and_then(|v| v.to_str().ok())
        .unwrap_or("");
    assert!(
        content_type.contains("text/html"),
        "expected text/html content-type, got: {content_type}"
    );

    let body_bytes = http_body_util::BodyExt::collect(response.into_body())
        .await
        .unwrap()
        .to_bytes();
    let body = String::from_utf8_lossy(&body_bytes);
    assert!(
        body.to_lowercase().contains("<!doctype html") || body.to_lowercase().contains("<html"),
        "expected HTML index.html body, got: {body}"
    );
}

#[tokio::test]
async fn test_spa_fallback_serves_index_html_and_api_health_returns_json() {
    let app = server::app();

    let spa_response: Response = app
        .clone()
        .oneshot(
            Request::builder()
                .uri("/dashboard/settings")
                .body(Body::empty())
                .unwrap(),
        )
        .await
        .unwrap();

    assert_eq!(spa_response.status(), StatusCode::OK);
    let spa_ct = spa_response
        .headers()
        .get("content-type")
        .and_then(|v| v.to_str().ok())
        .unwrap_or("");
    assert!(
        spa_ct.contains("text/html"),
        "expected text/html for SPA fallback, got: {spa_ct}"
    );

    let api_response: Response = app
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

    assert_eq!(api_response.status(), StatusCode::OK);
    let body_bytes = http_body_util::BodyExt::collect(api_response.into_body())
        .await
        .unwrap()
        .to_bytes();
    let body: serde_json::Value = serde_json::from_slice(&body_bytes).unwrap();
    assert_eq!(body["status"], "ok");
}
