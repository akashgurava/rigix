# Rigix: Project Scope & Intentions

## 1. Core Vision & Goal
- **Self-Hosted Multi-Platform Blueprint**: Rigix is a reusable, domain-agnostic Copier project template built to bootstrap self-hosted, multi-user applications (such as family finance trackers, investment dashboards, or homelab media managers).
- **Server-Authoritative SSOT**: A single compiled Rust executable acts as the Single Source of Truth (SSOT) for data models, persistence, business logic, API contracts (`openapi.json`), and the embedded static web client.
- **Strict Client Decoupling**: Frontend shells contain zero business logic, domain validation, or cross-folder workspace coupling—interacting with the backend strictly via generated OpenAPI contracts and local offline stores.

## 2. Key User & System Capabilities
- **Standardized Server Storage**: Standardized strictly on PostgreSQL 18 with async sqlx connection pooling, compile-time query verification, schema isolation (auth vs public), and concurrent analytical materialized views without ORM impedance mismatch (see ADR-0001).
- **Authentication & Server Health**: Ships out of the box with `GET /api/health` (implemented) and planned DB-backed JWT authentication (signup, login, refresh, logout) featuring refresh-token rotation and server-side revocation.
- **Multi-Platform Client Targets**: Provides decoupled scaffolding for active UI targets (`android`, `apple`, `web`), with `tauri` on hold until Tauri v3 GA (`RGX-55`), allowing downstream projects to retain only the platforms they intend to support via Copier prompts.
- **Offline Fallback Cache & FIFO Mutation Queue**: Clients fetch directly from the server when online and render from a local offline response fallback cache (`read_cache`) when disconnected; offline write actions enqueue into a persistent FIFO request queue without optimistic UI updates until server confirmation.
- **Unified Web & Desktop Delivery**: Serves a static client-side rendered (CSR) web bundle directly from the server binary; Tauri (on hold until Tauri v3 GA per `RGX-55`) is planned to wrap those exact web artifacts natively with a runtime-configurable server URL.

## 3. Tech & Architecture Decisions Agreed On
- **Backend Stack (`server/`)**: Standalone Rust crate using `axum`, `tokio`, `utoipa` (for `openapi.json` generation with typed status responses), `thiserror` for explicit domain errors, and `sqlx` with compile-time query macros (`query!`, `query_as!`), async connection pooling, and explicit domain errors without ORMs.
- **Frontend Architecture (`ui/*`)**: Pure-presentation MVI (Model–View–Intent) shells across Kotlin/Compose (`android`), Swift/SwiftUI (`apple`), and static CSR Solid 2.0 + Tailwind v4 (`ui/web`)—with the WebView wrapper (`ui/tauri`) on hold until Tauri v3 GA (`RGX-55`)—all deriving immutable types from `openapi.json`.
- **Client Local Persistence**: Standardized across Jetpack Room (Android), GRDB.swift (Apple), and `idb` IndexedDB (Web; planned for Tauri once resumed) with raw OpenAPI JSON envelopes and offline FIFO outbox (see ADR-0003 and `docs/specs/client-storage.md`).
- **Containerization & Healthcheck**: Multi-stage Docker build targeting `alpine:3.24` (non-root `rigix` user) with `/usr/local/bin/healthcheck.sh` shared between `Dockerfile` `HEALTHCHECK` and `docker-compose.yml`.
- **Template Scaffolding & Docs**: Uses Copier (`{{ project_name }}` substitutions and conditional UI directory exclusion via `_exclude` in `copier.yml`) so downstream repositories contain only active targets and docs.

## 4. Unresolved Questions & Open Items
- **Hard Lints & Static Analysis**: Finalizing `.clippy.toml` and workspace `[lints]` rules to complement `ADR-0006` server standards.
- **Concrete `copier.yml` & Remaining Targets**: Writing `copier.yml`, DB/auth endpoints (`ADR-0001`), `idb`/charts in `ui/web/`, and the remaining `ui/apple` skeleton (`ui/tauri` on hold until Tauri v3 GA per `RGX-55`).

## 5. Explicitly Out of Scope for v1
- **Domain-Specific Logic & Feature Views**: Any business calculations, domain schemas, or app-specific screens beyond baseline `/api/health` and JWT auth belong strictly in downstream projects, not in Rigix.
- **Root Cargo Workspaces & Shared Rust UI Crates**: No root `Cargo.toml` workspace or shared source-level crate coupling between `server/` and `ui/*`.
- **Optimistic UI Drift & SSR**: Clients wait for authoritative server confirmation before mutating state and do not use Server-Side Rendering (SSR).
- **Secondary Auth Providers & Monetization**: OIDC/LDAP integrations, external auth providers, and billing/monetization features are excluded from v1.
