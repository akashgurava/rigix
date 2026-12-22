# Coding Standards

Shared engineering and review standards across Rigix targets.

## Core Philosophy & Contract Strictness
- **Rigid, Strict, Opinionated**: All code in this repository must be rigid, strict, and opinionated. Do not accommodate loose, ambiguous, or fallback inputs from downstream consumers—all consumers must conform to strict data contracts.
- **Boundary-Crossing Errors**: UI platforms must represent API and boundary failures with dedicated typed error classes/structs (wrapping the server's generated `ErrorBody` when present, or client-specific error variants for transport/parse failures).
- **Strict Cross-Platform Types**: Verify that code generators preserve exact types and enums across platforms (never edit generated files, and never cast or downgrade generated enums to raw `string`s in handwritten code).
- **No Silent Error Dropping**: Never silently swallow, ignore, or drop errors.
- **No Type Erasure, Rule Loosening, or Fallbacks**: Never suggest or introduce type erasure, loosened rules, or unapproved fallback values. Inline code comments own any user-approved exception; do not repeat one-off exceptions in docs.
- **Comments (all targets)**: Explain non-obvious *why*s, summarize logical blocks `> 8` lines concisely, and forbid stale comments, redundant single-line *what* comments, commented-out code, and leftover `TODO`/`FIXME`s.

## 1. Shared Client-Layer Invariants (`ui/web`, `ui/android`, future clients)
- **Generated OpenAPI Contracts**: Use `Kubb` (`pnpm --filter web api:gen`) / `openapi-generator` outputs directly. Edit only the OpenAPI spec and regenerate rather than hand-writing DTOs or duplicating generated enums/types.
- **Recursive Schema-Drift Enforcement**: Strict unknown-field rejection must apply recursively to nested models, not just top-level responses (e.g., Moshi's `StrictFailOnUnknownFactory` on Android; Kubb-generated strict Zod schemas on Web).
- **Error Boundary Parsing**: Deserialize structured `ErrorBody` payloads at the API client boundary and map transport timeouts and malformed JSON to typed boundary errors.
- **Debug-Gated Logging**: Gate verbose HTTP/network logging on debug/dev builds; never log raw `5xx` bodies or sensitive headers in production.

## 2. Rust (`server/`)
- **Visibility**: Default to `pub(crate)` for internal modules; keep public API surface minimal.
- **Error Handling**: Zero `unwrap()` or `expect()` in production paths; propagate typed errors.
- **Docstrings**: Module-level `//!` and item-level `///` docstrings on all new/modified modules and items (functions, structs, enums, and type aliases — public, `pub(crate)`, and private), with `# Errors` linking concrete error types on `Result`-returning functions and `# Panics` where applicable.
- **Middleware Scoping**: Scope API-specific middleware (e.g., `bind_request_id` header checks) to `/api/*` so static/SPA fallback routes remain accessible to browsers.

## 3. Web (`ui/web/`)
- See [docs/agents/ts-standards.md](agents/ts-standards.md) for all TypeScript/SolidJS strictness, explicitness, and TSDoc rules.

## 4. Android (`ui/android/`)
- **UI**: Use Jetpack Compose Foundation (`minSdk = 34`, `compileSdk = 37` with `minorApiLevel = 1`, `targetSdk = 37`) without Material UI unless explicitly specified.
- **Tooling**: Keep Gradle wrapper, AGP, Kotlin, and Maven dependencies at verified latest stable `<release>` versions.
- **KDoc**: Document public classes, interfaces, `companion object`s, and functions.
- **Contracts**: Enforce recursive Moshi unknown-field rejection (`StrictFailOnUnknownFactory`), mapping `ErrorBody` to `ApiError.HttpError`, timeouts to `ApiError.TimeoutError`, network errors to `ApiError.NetworkError`, and `JsonDataException`, `JsonEncodingException`, or empty response bodies to `ApiError.ParseError` (surfaced per `HealthMonitor`).
- **Logging**: Gate `HttpLoggingInterceptor` and failure logs on `BuildConfig.DEBUG`.

## 5. Docker (`Dockerfile`, `docker-compose.yml`)
- **Non-Root Runtime**: Always create and switch to a non-root `USER` in the final runtime stage.
- **Pinning**: Pin base image versions explicitly (e.g., `node:26-alpine`, `rust:1.98-alpine`, `alpine:3.24`).
- **Healthcheck**: Share a single healthcheck script between `Dockerfile` `HEALTHCHECK` and `docker-compose.yml`.

## 6. Tool-Enforced vs. Review-Enforced
Standards reviewers skip presence/syntax checks enforced by target tooling and focus on the **Review-Enforced** column (alongside Sections 1–5 and [docs/agents/ts-standards.md](agents/ts-standards.md); Section 5 Docker rules have no automated linter and are review-enforced):

| Target | Tool-Enforced (Skip in Review) | Review-Enforced (Check in `/code-review`) |
| --- | --- | --- |
| **Rust (`server/`)** | `cargo fmt`; `[lints.rust]` (`unsafe_code`, `unreachable_pub`, `missing_debug_implementations`, `missing_docs` on `pub`); `[lints.clippy]` (`unwrap_used`, `expect_used`, `panic`, `todo`, `unimplemented`, `dbg_macro`, `print_stdout`, `print_stderr`, `cast_possible_truncation`, `cast_possible_wrap`, `cast_sign_loss`, `missing_errors_doc`, `missing_panics_doc` on `pub`) | Sections 1–2 (`//!` / `///` completeness on `pub(crate)` & private items, docstring accuracy), ADR/domain contracts, and `scripts/find-loose-rust.sh` (`#[allow(`) |
| **Web (`ui/web/`)** | `tsc --noEmit` (`strict`, `noUncheckedIndexedAccess`, `exactOptionalPropertyTypes`, `erasableSyntaxOnly`, `noUnused*`); Biome (`noExplicitAny`, `noImplicitAnyLet`, `noNonNullAssertion`, `noEnum`, `noNamespace`, `noVar`, `noFloatingPromises`, `useImportType`/`useExportType`, `useReadonlyClassProperties`, `noRestrictedTypes`, `noRestrictedGlobals`); GritQL (`undefined`, `as` casts except `as const`, `Object.assign`) | Section 1 & [docs/agents/ts-standards.md](agents/ts-standards.md) (`readonly`, pure object annotations, exhaustive `switch`, `@module`, `@throws`, Zod parsing), and `scripts/find-loose-ts.sh` |
| **Android (`ui/android/`)** | `ktlint`; `detekt` (`UnsafeCallOnNullableType`, `UnsafeCast`, `TooGenericExceptionCaught`, `SwallowedException`, `ForbiddenMethodCall`, `UndocumentedPublicClass`/`Function`); `lintDebug`; `allWarningsAsErrors` | Sections 1 & 4 (recursive Moshi strictness, `ApiError` mapping, `BuildConfig.DEBUG` log gating, `companion object` KDoc), and `scripts/find-loose-kotlin.sh` |
