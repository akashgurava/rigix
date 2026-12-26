# Coding Standards

Shared engineering and review standards across Rigix targets.

## Core Philosophy & Contract Strictness
- **Strict Contracts**: Require downstream consumers to conform to strict data contracts; do not accommodate loose, ambiguous, or fallback inputs.
- **Boundary-Crossing Errors**: Represent API, transport, and parse failures with dedicated typed error classes/structs at the client boundary (see §1).
- **Strict Cross-Platform Types**: Verify that code generators preserve exact types and enums across platforms, keeping generated enum types intact in handwritten code rather than casting or downgrading them to raw `string`s.
- **No Silent Error Dropping**: Propagate, map to a typed boundary error, or surface all errors; never silently swallow, ignore, or drop them.
- **No Type Erasure, Rule Loosening, or Fallbacks**: Preserve exact static types, strict lint/compiler rules, and explicit error propagation; never suggest or introduce type erasure, loosened rules, or unapproved fallback values. Inline code comments own any user-approved exception.
- **Comments (all targets)**: Explain non-obvious *why*s, summarize logical blocks `> 8` lines concisely, and keep comments current and free of redundant single-line *what* comments, commented-out code, or leftover `TODO`/`FIXME`s.

## 1. Shared Client-Layer Invariants (`ui/web`, `ui/android`, `ui/apple`, future clients)
- **Generated OpenAPI Contracts**: Regenerate `docs/specs/openapi.json` from `server/` (`cd server && cargo run --bin export-openapi`) before running `Kubb` (`pnpm --filter web api:gen`), `openapi-generator`, or `swift-openapi-generator`; consume generated outputs directly rather than hand-writing DTOs or duplicating generated enums/types.
- **Recursive Schema-Drift Enforcement**: Strict unknown-field rejection must apply recursively to nested models, not just top-level responses (e.g., Moshi's `StrictFailOnUnknownFactory` on Android; Kubb-generated strict Zod schemas on Web).
- **Error Boundary Parsing**: Deserialize structured `ErrorBody` payloads at the API client boundary into typed boundary error variants and map transport timeouts and malformed JSON to explicit client error variants.
- **Debug-Gated Logging**: Gate verbose HTTP/network logging on debug/dev builds; never log raw `5xx` bodies or sensitive headers in production.

## 2. Rust (`server/`)
- **Visibility**: Default to `pub(crate)` for internal modules; keep public API surface minimal.
- **Error Handling**: Propagate typed errors in production paths instead of calling `unwrap()` or `expect()`.
- **Docstrings**: Module-level `//!` and item-level `///` docstrings on all new/modified modules and items (functions, structs, enums, and type aliases — public, `pub(crate)`, and private), with `# Errors` linking concrete error types on `Result`-returning functions and `# Panics` where applicable.
- **Middleware Scoping**: Scope API-specific middleware (e.g., `bind_request_id` header checks) to `/api/*` so static/SPA fallback routes remain accessible to browsers.

## 3. Web (`ui/web/`)
- See [docs/agents/ts-standards.md](agents/ts-standards.md) for all TypeScript/SolidJS strictness, explicitness, and TSDoc rules.

## 4. Android & Apple (`ui/android/`, `ui/apple/`)
- **Android**: See [docs/agents/targets/android.md](agents/targets/android.md) for Android SDK, Compose Foundation, KDoc, Moshi/Retrofit `ApiError` mapping, and `BuildConfig.DEBUG` logging standards.
- **Apple**: See [docs/agents/targets/apple.md](agents/targets/apple.md) for Swift 6/SwiftUI, `swiftlint`/`swiftformat`, Swift OpenAPI Generator, and Swift Testing standards.

## 5. Docker (`Dockerfile`, `docker-compose.yml`)
- **Non-Root Runtime**: Always create and switch to a non-root `USER` in the final runtime stage.
- **Pinning**: Pin base image versions explicitly (e.g., `node:26-alpine`, `rust:1.98-alpine`, `alpine:3.24`).
- **Healthcheck**: Share a single healthcheck script between `Dockerfile` `HEALTHCHECK` and `docker-compose.yml`.

## 6. Tool-Enforced vs. Review-Enforced
Standards reviewers skip presence/syntax checks enforced by target tooling and focus on the **Review-Enforced** column (alongside Sections 1–5 and [docs/agents/ts-standards.md](agents/ts-standards.md); Section 5 Docker rules have no automated linter and are review-enforced):

| Target | Tool-Enforced (Skip in Review) | Review-Enforced (Check in `/code-review`) |
| --- | --- | --- |
| **Rust (`server/`)** | `cargo fmt`; `[lints.rust]` (`unsafe_code`, `unreachable_pub`, `missing_debug_implementations`, `missing_docs` on `pub`); `[lints.clippy]` (`unwrap_used`, `expect_used`, `panic`, `todo`, `unimplemented`, `dbg_macro`, `print_stdout`, `print_stderr`, `cast_possible_truncation`, `cast_possible_wrap`, `cast_sign_loss`, `missing_errors_doc`, `missing_panics_doc` on `pub`) | Sections 1–2 (`//!` / `///` completeness on `pub(crate)` & private items, docstring accuracy), ADR/domain contracts, and `scripts/find-loose-rust.sh` (`#[allow(`) |
| **Web (`ui/web/`)** | `tsc --noEmit` (`strict`, `noUncheckedIndexedAccess`, `exactOptionalPropertyTypes`, `erasableSyntaxOnly`, `noUnused*`); Biome (`noExplicitAny`, `noImplicitAnyLet`, `noNonNullAssertion`, `noEnum`, `noNamespace`, `noVar`, `noFloatingPromises`, `useImportType`/`useExportType`, `useReadonlyClassProperties`, `noRestrictedTypes`, `noRestrictedGlobals`); GritQL (`undefined`, `as` casts except `as const`, `Object.assign`) | Section 1 & [docs/agents/ts-standards.md](agents/ts-standards.md) (`readonly`, plain-object literal annotations, exhaustive `switch`, `@module`, `@throws`, Zod parsing), and `scripts/find-loose-ts.sh` |
| **Android (`ui/android/`)** | `ktlint`; `detekt` (`UnsafeCallOnNullableType`, `UnsafeCast`, `TooGenericExceptionCaught`, `SwallowedException`, `ForbiddenMethodCall`, `UndocumentedPublicClass`/`Function`); `lintDebug`; `allWarningsAsErrors` | Section 1 & [docs/agents/targets/android.md](agents/targets/android.md) (recursive Moshi strictness, `ApiError` mapping, `BuildConfig.DEBUG` log gating, `companion object` KDoc), and `scripts/find-loose-kotlin.sh` |
| **Apple (`ui/apple/`)** | `swiftlint` (`ui/apple/.swiftlint.yml`); `swiftformat` (`ui/apple/.swiftformat`); `swift build` / `swift test` with `-Xswiftc -warnings-as-errors` | Section 1 & [docs/agents/targets/apple.md](agents/targets/apple.md) (Swift OpenAPI Generator usage, Keychain credential boundaries, Swift Testing coverage) |
