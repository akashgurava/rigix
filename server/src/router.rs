//! HTTP router assembly and request-tracing / correlation middleware.

use axum::{
    Router,
    body::Body,
    http::Request,
    middleware::{self, Next},
    response::Response,
    routing::get,
};
use tower_http::{
    request_id::{MakeRequestUuid, PropagateRequestIdLayer, SetRequestIdLayer},
    trace::TraceLayer,
};

use crate::app::{
    ClientOs, ClientPlatform, MandatoryHeader, REQUEST_ID, UNKNOWN_REQUEST_HEADER, X_CLIENT_OS,
    X_CLIENT_PLATFORM, X_CLIENT_VERSION, X_IDEMPOTENCY_KEY, X_REQUEST_ID, X_SESSION_ID,
};
use crate::error::{AppError, HeaderErrorKind};
use crate::handlers::health::health_handler;
use crate::static_assets::static_handler;

/// Extracts an optional header value as `&str` if present and valid ASCII.
fn optional_header<'a, B>(
    request: &'a Request<B>,
    name: &axum::http::HeaderName,
) -> Option<&'a str> {
    request.headers().get(name).and_then(|v| v.to_str().ok())
}

/// Extracts a mandatory non-empty ASCII header value.
///
/// # Errors
///
/// Returns [`AppError::InvalidRequestHeader`] when `header` is missing, contains non-ASCII
/// bytes, or trims to an empty string.
fn require_header<B>(request: &Request<B>, header: MandatoryHeader) -> Result<&str, AppError> {
    let value = request
        .headers()
        .get(header.header_name())
        .ok_or_else(|| AppError::InvalidRequestHeader {
            kind: HeaderErrorKind::Missing,
            header,
            reason: "header is missing".to_string(),
            origin: "SERVER.ROUTER.HEADER.MISSING",
        })?
        .to_str()
        .map_err(|_| AppError::InvalidRequestHeader {
            kind: HeaderErrorKind::Invalid,
            header,
            reason: "header contains non-ASCII bytes".to_string(),
            origin: "SERVER.ROUTER.HEADER.NON_ASCII",
        })?
        .trim();

    if value.is_empty() {
        return Err(AppError::InvalidRequestHeader {
            kind: HeaderErrorKind::Invalid,
            header,
            reason: "header is empty".to_string(),
            origin: "SERVER.ROUTER.HEADER.EMPTY",
        });
    }

    Ok(value)
}

/// Binds `x-request-id` into task-local storage and validates mandatory client headers.
///
/// # Errors
///
/// Returns [`AppError::InvalidRequestHeader`] when any mandatory client header is missing,
/// contains non-ASCII bytes, trims to empty, or fails [`ClientPlatform`] / [`ClientOs`] parsing.
async fn bind_request_id(request: Request<Body>, next: Next) -> Result<Response, AppError> {
    let request_id = optional_header(&request, &X_REQUEST_ID)
        // # User verified allow for request id fallback unknown
        .unwrap_or(UNKNOWN_REQUEST_HEADER)
        .to_string();

    REQUEST_ID
        .scope(request_id, async {
            require_header(&request, MandatoryHeader::SessionId)?;
            let platform = require_header(&request, MandatoryHeader::ClientPlatform)?;
            platform
                .parse::<ClientPlatform>()
                .map_err(|err| AppError::InvalidRequestHeader {
                    kind: HeaderErrorKind::InvalidEnum,
                    header: MandatoryHeader::ClientPlatform,
                    reason: err.to_string(),
                    origin: "SERVER.ROUTER.HEADER.INVALID_PLATFORM",
                })?;
            let os = require_header(&request, MandatoryHeader::ClientOs)?;
            os.parse::<ClientOs>()
                .map_err(|err| AppError::InvalidRequestHeader {
                    kind: HeaderErrorKind::InvalidEnum,
                    header: MandatoryHeader::ClientOs,
                    reason: err.to_string(),
                    origin: "SERVER.ROUTER.HEADER.INVALID_OS",
                })?;
            require_header(&request, MandatoryHeader::ClientVersion)?;

            Ok(next.run(request).await)
        })
        .await
}

/// Builds the Axum [`Router`] with all routes and observability middleware layers.
pub fn app() -> Router {
    let api_router = Router::new()
        .route("/health", get(health_handler))
        .layer(middleware::from_fn(bind_request_id));

    Router::new()
        .nest("/api", api_router)
        .fallback(static_handler)
        .layer(PropagateRequestIdLayer::new(X_REQUEST_ID.clone()))
        .layer(
            TraceLayer::new_for_http().make_span_with(|request: &Request<_>| {
                tracing::debug_span!(
                    "http_request",
                    method = %request.method(),
                    uri = %request.uri(),
                    // # User verified allow for request id fallback unknown
                    request_id = %optional_header(request, &X_REQUEST_ID).unwrap_or(UNKNOWN_REQUEST_HEADER),
                    session_id = optional_header(request, &X_SESSION_ID),
                    client_platform = optional_header(request, &X_CLIENT_PLATFORM),
                    client_os = optional_header(request, &X_CLIENT_OS),
                    client_version = optional_header(request, &X_CLIENT_VERSION),
                    idempotency_key = optional_header(request, &X_IDEMPOTENCY_KEY),
                )
            }),
        )
        .layer(SetRequestIdLayer::new(
            X_REQUEST_ID.clone(),
            MakeRequestUuid,
        ))
}
