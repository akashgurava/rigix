# ADR-0007: Rust Server Standards & Request Contract

- **Status**: Accepted
- **Date**: 2026-11-28

## Context

As Rigix prepares to scaffold multiple client targets (`ui/web`, desktop, mobile), the Rust backend (`server/`) needs strict, non-negotiable conventions for request headers, configuration, error reporting, and OpenAPI fidelity so clients and agents cannot introduce silent fallbacks or unvalidated strings.

## Decision

1. **Mandatory Client Headers (`400 Bad Request` on Failure)**:
   - All routes (including `/api/health`) require `x-session-id`, `x-client-platform` (validated against `ClientPlatform`: `web | desktop | ios | android | cli`), and `x-client-version`.
   - Missing, empty, or non-ASCII values are rejected at the router boundary with `400 Bad Request` (`ErrorCode::InvalidRequestHeader`).
   - `x-request-id` is auto-generated via `MakeRequestUuid` when absent.
   - `x-idempotency-key` is optional and omitted from spans when not sent.
2. **Typed Startup Configuration (`ServerConfig`)**:
   - `ServerConfig` lives in `server/src/config.rs` (re-exported from `lib.rs`) and parses `HOST`, `PORT`, and `LOG_FORMAT` (`LogFormat::{Pretty, Json}`) once at startup, failing fast on invalid values.
3. **Structured Error Codes & Origin Format**:
   - `ErrorBody.code` is a strict `ErrorCode` enum (`SCREAMING_SNAKE_CASE`), emitted as an OpenAPI `enum`.
   - `origin` follows `<SURFACE>.<LAYER>.<ACTION>.<DETAIL>` (where `<SURFACE>` is `SERVER` or `UI`), e.g., `SERVER.ROUTER.HEADER.MISSING`.
4. **Strict OpenAPI Contract**:
   - All request/response schemas use `#[serde(deny_unknown_fields)]` (`additionalProperties: false`).
   - Every route must document `ErrorBody` for all error status codes it can return, verified by `server/tests/openapi/`.

## Consequences

- Automated health probes and `curl` calls must pass `x-session-id`, `x-client-platform`, and `x-client-version`.
- `docs/specs/openapi.json` remains a strict, zero-drift contract for `ui/web` TypeScript client generation.
