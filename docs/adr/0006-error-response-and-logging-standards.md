# ADR-0006: Rust Server Standards, Error Responses, and Logging

## Status
Accepted

## Context
Rigix serves a compiled Rust/Axum backend (`server/`) consumed by multiple decoupled Presentation Shells (`ui/web`, `ui/android`, `ui/apple`; `ui/tauri` on hold until Tauri v3 GA per `RGX-55`) and AI coding assistants.
- Downstream clients rely on HTTP status codes (`4xx` vs `5xx`) for Mutation Queue (FIFO Outbox) Head-of-Line Blocking vs retryable backoff, and need machine-readable error codes rather than parsing English strings.
- AI assistants and developers need coded, searchable error identifiers and call-site origin context to diagnose failures from evidence without digging through obscured stack traces.
- Server-side error logging must happen in a single, deterministic boundary so no error is silently swallowed or logged inconsistently, and clients must not introduce unvalidated strings or silent fallbacks.

## Decision

### 1. Response Structure (`ServerResponse<T>`) & Strict OpenAPI
- Handlers return `ServerResponse<T>`, defined as `Result<ServerSuccess<T>, AppError>`.
- **2xx Success (`ServerSuccess<T>`)**: Returns raw JSON `T` without an outer `{ "data": ... }` wrapper (`200 OK` implemented in `server/src/response.rs`; `201 Created` and `204 No Content` reserved as future variants) for clean `utoipa` OpenAPI codegen and client deserialization.
- **4xx / 5xx Error (`AppError`)**: Returns a structured JSON error object:
  ```json
  {
    "code": "SYSTEM_TIME_ERROR",
    "message": {
      "short": "Internal Server Error",
      "extra": "Could not determine server time"
    },
    "request_id": "550e8400-e29b-41d4-a716-446655440000",
    "origin": "SERVER.ROUTE_HANDLER.HEALTH.SYS_TIME",
    "repair_guide": "docs/errors.md#SYSTEM_TIME_ERROR"
  }
  ```
  - *(Example shows debug-mode fields; target release contract masks `5xx` `message.extra` to `"Internal Server Error"` and serializes `origin`/`repair_guide` as `null` — see Consequences for the current `server/src/error.rs` gap.)*
  - `code`: Strict `ErrorCode` enum (`SCREAMING_SNAKE_CASE`), emitted as an OpenAPI `enum`.
  - `message`: Human-safe summary (`short` and `extra`; target release contract masks `5xx` `message.extra` to `"Internal Server Error"` — see Consequences for the current gap).
  - `request_id`: UUIDv4 generated via `MakeRequestUuid` (when absent) correlating HTTP responses with server logs.
  - `origin`: Standardized `<SURFACE>.<LAYER>.<ACTION>.<DETAIL>` identifier (where `<SURFACE>` is `SERVER` or `UI`), included in debug/dev builds (`null` in release builds) and always logged server-side.
  - `repair_guide`: Derived from `ErrorCode`, included in debug/dev builds (`null` in release builds).
- **Strict OpenAPI Contract**: All request/response schemas use `#[serde(deny_unknown_fields)]` (`additionalProperties: false`), and every route must document `ErrorBody` for all error status codes it can return, verified by `server/tests/openapi/`.

### 2. Mandatory Client Headers (`400 Bad Request` on Failure)
- All `/api/*` routes (including `/api/health`) require:
  - `x-session-id`: non-empty ASCII session identifier.
  - `x-client-platform`: validated against `ClientPlatform` (`web | android | apple | cli | docker`) — identifies which client shell/codebase sent the request. (`tauri` temporarily removed while `ui/tauri` is on hold for Tauri v3 GA per `RGX-55`.)
  - `x-client-os`: validated against `ClientOs` (`android | ios | macos | windows | linux | browser`) — identifies the host OS (`ipados` is collapsed into `ios`; `unknown` is rejected).
  - `x-client-version`: non-empty ASCII client build/version string.
- Missing, empty, non-ASCII, or unrecognized values are rejected at the router boundary with `400 Bad Request` (`ErrorCode::InvalidRequestHeader`). Platform and OS errors return distinct messages listing all valid values.
- Both `ClientPlatform` and `ClientOs` are exported in `docs/specs/openapi.json` (`components.schemas`) and referenced as header parameters on documented routes.
- `x-request-id` is auto-generated via `MakeRequestUuid` when absent and returned in the response header.
- `x-idempotency-key` is optional and omitted from spans when not sent.

### 3. Granular `AppError` & Single-Point Logging
- `AppError` uses specific, granular enum variants (e.g., `InvalidRequestHeader`, `SystemTimeError`, `TimestampOverflow`) rather than generic catch-alls.
- `AppError::into_response` is the **single place** on the server where errors are logged (`tracing::error!` for `5xx`, `tracing::warn!` for `4xx`) with full internal cause, `code`, `origin`, and `request_id`.

### 4. Typed Startup Configuration & Structured Logging
- `ServerConfig` (`server/src/config.rs`, re-exported from `lib.rs`) parses `HOST`, `PORT`, and `LOG_FORMAT` (`LogFormat::{Pretty, Json}`) once at startup, failing fast on invalid values.
- `tracing-subscriber` is configured with `EnvFilter` (`RUST_LOG`), defaulting to `pretty` format in debug builds and `json` format in release/production builds.

### 5. Rust Documentation Standards
- Enforce `//!` module docstrings and `///` item docstrings (including private items and `# Errors`/`# Panics`) across `server/` per [docs/CODING_STANDARDS.md](../CODING_STANDARDS.md) §2.

## Consequences
- **Positive**: Consistent client error handling across all Presentation Shells; zero silent error swallowing; instant `git grep` traceability from error code/origin to source line; strict zero-drift `docs/specs/openapi.json` for `ui/web` codegen.
- **Negative**: Automated health probes and `curl` calls must pass `x-session-id`, `x-client-platform`, `x-client-os`, and `x-client-version`, and new failure modes require explicit `AppError` / `ErrorCode` variants.
- **Current Implementation Gap**: `server/src/error.rs` currently emits `public_message()` `extra` in release builds for `5xx` variants until its masking fix lands.
