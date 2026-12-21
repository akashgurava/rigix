# Coding Standards

Shared engineering and review standards across Rigix targets.

## Core Philosophy & Contract Strictness
- **Rigid, Strict, Opinionated**: All code in this repository must be rigid, strict, and opinionated. Do not accommodate loose, ambiguous, or fallback inputs from downstream consumers—all consumers must conform to strict data contracts.
- **Boundary-Crossing Errors**: UI platforms must represent every Rust error crossing the `utoipa`/OpenAPI boundary with a dedicated custom error class/struct (using the generated error model when available, or a custom class/struct otherwise).
- **Strict Cross-Platform Types**: Verify that code generators preserve exact types and enums across platforms (never edit generated files, and never cast or downgrade generated enums to raw `string`s in handwritten code).
- **No Silent Error Dropping**: Never silently swallow, ignore, or drop errors.
- **No Type Erasure, Rule Loosening, or Fallbacks**: Never suggest or introduce type erasure, loosened rules, or unapproved fallback values (`High` violation). Inline code comments own any user-approved exception; do not repeat one-off exceptions in docs.

## 1. Shared Client-Layer Invariants (`ui/web`, `ui/android`, future clients)
- **Generated OpenAPI Contracts**: Use `Kubb` (`pnpm --filter web api:gen`) / `openapi-generator` outputs directly. Edit only the OpenAPI spec and regenerate rather than hand-writing DTOs or duplicating generated enums/types.
- **Recursive Schema-Drift Enforcement**: Strict unknown-field rejection (e.g., Moshi `StrictFailOnUnknownFactory`) must apply recursively to nested models, not just top-level responses.
- **Error Boundary Parsing**: Deserialize structured `ErrorBody` payloads at the API client boundary; map transport timeouts to `Unreachable` (`TimeoutError -> Unreachable`) and `JsonEncodingException` / malformed JSON to `ParseError`.
- **Debug-Gated Logging**: Gate verbose HTTP/network logging (e.g., `HttpLoggingInterceptor`) on `BuildConfig.DEBUG` / dev mode; never log raw `5xx` bodies or sensitive headers in production.

## 2. Rust (`server/`)
- **Visibility**: Default to `pub(crate)` for internal modules; keep public API surface minimal.
- **Error Handling**: Zero `unwrap()` or `expect()` in production paths; propagate typed errors.
- **Docstrings**: Module-level `//!` and item-level `///` docstrings on all new/modified modules and functions (public, `pub(crate)`, and private helpers), with `# Errors` linking concrete error types on `Result`-returning functions.
- **Middleware Scoping**: Scope API-specific middleware (e.g., `bind_request_id` header checks) to `/api/*` so static/SPA fallback routes remain accessible to browsers.

## 3. Web (`ui/web/`)
- See `docs/agents/ts-standards.md` for full TypeScript/SolidJS rules.
- **Type Explicitness**: Require `readonly` properties/`readonly T[]` and explicit type annotations on pure object initializers.
- **TSDoc**: Include `@module` TSDoc headers (including tests) and docstrings on exported components/helpers.
- **Refs**: Type DOM refs with `| null = null` (e.g., `HTMLDialogElement | null = null`), not `undefined`.

## 4. Android (`ui/android/`)
- **UI**: Use Jetpack Compose Foundation (`minSdk = 34`, `compileSdk = 36`, `targetSdk = 36`) without Material UI unless explicitly specified.
- **Tooling**: Keep Gradle wrapper, AGP, Kotlin, and Maven dependencies at verified latest stable `<release>` versions (use `/rigix-deps`).
- **KDoc**: Document public classes, interfaces, and functions.

## 5. Docker (`Dockerfile`, `docker-compose.yml`)
- **Non-Root Runtime**: Always create and switch to a non-root `USER` in the final runtime stage.
- **Pinning**: Pin base image versions explicitly (e.g., `node:26-alpine`, `rust:1.98-alpine`, `alpine:3.24`).
- **Healthcheck**: Share a single healthcheck script between `Dockerfile` `HEALTHCHECK` and `docker-compose.yml`.

## 6. Tool-Enforced vs. Review-Enforced
Standards reviewers skip items already enforced by target tooling and focus on the **Review-Enforced** column:

| Target | Tool-Enforced (Skip in Review) | Review-Enforced (Check in `/code-review`) |
| --- | --- | --- |
| **Rust (`server/`)** | `cargo fmt`; Clippy (`unsafe_code`, `unwrap_used`, `expect_used`, `panic`, `todo`, `unimplemented`, `dbg_macro`, `print_stdout`, `print_stderr`, `cast_*`, `unreachable_pub`, `missing_debug_implementations`, `missing_docs`, `missing_errors_doc`, `missing_panics_doc`) | `pub(crate)` internal visibility, `/api/*` middleware scoping, `///` & `# Errors` on all modified functions (including private), accurate docstring wording (``[`ConfigError`]``), `#[allow(` justification (`scripts/find-loose-rust.sh`), ADR/domain contracts |
| **Web (`ui/web/`)** | `tsc --noEmit` (`strict`, `noUncheckedIndexedAccess`, `exactOptionalPropertyTypes`, `erasableSyntaxOnly`, `noUnused*`); Biome (`noExplicitAny`, `noImplicitAnyLet`, `noNonNullAssertion`, `noEnum`, `noNamespace`, `noVar`, `noFloatingPromises`, `useImportType`/`useExportType`, `useReadonlyClassProperties`, `noRestrictedTypes`, `noRestrictedGlobals`); GritQL (`undefined`, `as` casts except `as const`, `Object.assign`) | `readonly` state/interfaces, explicit type annotations on pure object initializers, exhaustive `switch` (`assertNever`), `@module` (including tests)/`@throws` TSDoc, Zod boundary parsing, `unknown`/`??`/`?.`/`?:`/`JSON.parse` (`scripts/find-loose-ts.sh`) |
| **Android (`ui/android/`)** | `ktlint`; `detekt` (`UnsafeCallOnNullableType`, `UnsafeCast`, `TooGenericExceptionCaught`, `SwallowedException`, `ForbiddenMethodCall`, `UndocumentedPublicClass`/`Function`); `lintDebug`; `allWarningsAsErrors` | Recursive Moshi unknown-field rejection, `ErrorBody` -> `ApiError` mapping, `BuildConfig.DEBUG` log gating, `!!`/`as`/`lateinit`/`GlobalScope`/`catch` sites (`scripts/find-loose-kotlin.sh`) |
