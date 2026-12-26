# Rigix: Project Scope & Intentions

## 1. Core Vision & Goal
- **Self-Hosted Multi-Platform Blueprint**: Rigix is a reusable, domain-agnostic Copier project template built to bootstrap self-hosted, multi-user applications (such as family finance trackers, investment dashboards, or homelab media managers).
- **Server-Authoritative SSOT**: A single compiled Rust executable acts as the Single Source of Truth (SSOT) for data models, persistence, business logic, API contracts (`openapi.json`), and the embedded static web client.
- **Strict Client Decoupling**: Frontend shells contain zero business logic, domain validation, or cross-folder workspace coupling—interacting with the backend strictly via generated OpenAPI contracts and local offline stores.

## 2. Key User & System Capabilities
- **Standardized Server Storage**: Standardized strictly on PostgreSQL 18 with async sqlx connection pooling, compile-time query verification, schema isolation (auth vs public), and concurrent analytical materialized views without ORM impedance mismatch (see ADR-0001).
- **Authentication & Server Health**: Ships out of the box with `GET /api/health` (implemented) and planned DB-backed JWT authentication (signup, login, refresh, logout) featuring refresh-token rotation and server-side revocation.
- **Multi-Platform Client Targets**: Provides decoupled scaffolding for active UI targets (`android`, `apple`, `web`), allowing downstream projects to retain only the platforms they intend to support via Copier prompts.
- **Offline Fallback Cache & FIFO Mutation Queue**: Clients fetch directly from the server when online and render from a local offline response fallback cache (`read_cache`) when disconnected; offline write actions enqueue into a persistent FIFO request queue without optimistic UI updates until server confirmation.
- **Unified Web Delivery**: Serves a static client-side rendered (CSR) web bundle directly from the server binary.

## 3. Tech & Architecture Decisions Agreed On
- **Backend Stack (`server/`)**: Standalone Rust crate using `axum`, `tokio`, `utoipa` (for `docs/specs/openapi.json` generation with typed `ServerResponse<T>` / `ErrorBody` schemas and mandatory client headers per `ADR-0006`), `thiserror` for explicit domain errors (`docs/errors.md`), and planned `sqlx` compile-time query macros (`query!`, `query_as!`) without ORMs.
- **Frontend Architecture (`ui/*`)**: Pure-presentation MVI (Model–View–Intent) shells across Kotlin/Compose (`ui/android`, Retrofit/Moshi codegen implemented), Swift/SwiftUI (`ui/apple`, SwiftPM `RigixCore`/`RigixUI`/`RigixApp` + `swift-openapi-generator` implemented), and static CSR Solid 2.0 + Tailwind v4 (`ui/web`, Kubb codegen + Axum `rust-embed` implemented; `idb`, ECharts, and TanStack Table pending), all deriving immutable types from `docs/specs/openapi.json`.
- **Client Local Persistence**: Standardized across Jetpack Room (Android), GRDB.swift (Apple), and `idb` IndexedDB (Web) with raw OpenAPI JSON envelopes (`read_cache`) and offline FIFO outbox (`mutation_outbox`) (pending implementation per `ADR-0003`, `ADR-0004`, `docs/specs/client-storage.md`, and `docs/specs/outbox-sync.md`).
- **Containerization & Healthcheck**: Multi-stage Docker build targeting `alpine:3.24` (non-root `rigix` user) with `/usr/local/bin/healthcheck.sh` shared between `Dockerfile` `HEALTHCHECK` and `docker-compose.yml`.
- **Template Scaffolding & Docs**: Uses Copier (`{{ project_name }}` substitutions and conditional UI directory exclusion via `_exclude` in `copier.yml`) so downstream repositories contain only active targets and docs (`ADR-0005`, `docs/specs/copier-template.md`).

## 4. Unresolved Questions & Open Items
- **Clippy Thresholds (`server/clippy.toml`)**: Test-allowance settings (`allow-unwrap-in-tests`, `allow-expect-in-tests`, `allow-panic-in-tests`) are active in `server/clippy.toml` alongside `[lints.rust]` and `[lints.clippy]` in `server/Cargo.toml`; additional Clippy thresholds remain optional.
- **Concrete `copier.yml` & Remaining Deliverables**: Implementing `copier.yml`, PostgreSQL/JWT auth endpoints (`ADR-0001`), `idb`/ECharts/TanStack Table in `ui/web/`, Room/GRDB local storage and outbox sync across `ui/*` (`ADR-0003`, `ADR-0004`), and expanding `ui/apple/` app views beyond the SwiftPM skeleton.
- **Desktop Shell (`ui/tauri`)**: Deferred on hold until Tauri v3 GA (`docs/agents/targets/tauri.md`).

## 5. Explicitly Out of Scope for v1
- **Domain-Specific Logic & Feature Views**: Any business calculations, domain schemas, or app-specific screens beyond baseline `/api/health` and JWT auth belong strictly in downstream projects, not in Rigix.
- **Root Cargo Workspaces & Shared Rust UI Crates**: No root `Cargo.toml` workspace or shared source-level crate coupling between `server/` and `ui/*`.
- **Optimistic UI Drift & SSR**: Clients wait for authoritative server confirmation before mutating state and do not use Server-Side Rendering (SSR).
- **Secondary Auth Providers & Monetization**: OIDC/LDAP integrations, external auth providers, and billing/monetization features are excluded from v1.
