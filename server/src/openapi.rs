//! OpenAPI specification assembly for the Rigix server.

use utoipa::OpenApi;

use crate::handlers::health::{__path_health_handler, HealthResponse};

#[derive(OpenApi)]
#[openapi(
    paths(health_handler),
    components(schemas(HealthResponse)),
    info(
        title = "Rigix Server API",
        version = "0.1.0",
        description = "Backend API specification for Rigix."
    )
)]
struct ApiDoc;

/// Builds and returns the server's OpenAPI specification.
pub fn openapi_spec() -> utoipa::openapi::OpenApi {
    ApiDoc::openapi()
}
