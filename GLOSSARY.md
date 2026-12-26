# Rigix Domain Glossary

Rigix is a reusable Copier project template for bootstrapping self-hosted, multi-user applications with a server-authoritative Single Source of Truth and decoupled presentation-only client shells.

## Language

### Architecture & Storage Pipeline

**Single Source of Truth (SSOT)**:
The authoritative PostgreSQL database and backend server runtime that owns all data schemas, validation, persistence, and state transitions.
_Avoid_: Client-side store, distributed truth, offline authority

**Auth Schema (`auth`)**:
The dedicated PostgreSQL schema containing Rigix baseline infrastructure (users, credentials, refresh-token rotation, session revocations).
_Avoid_: User table in public, core schema

**Domain Schema (`public`)**:
The PostgreSQL schema reserved entirely for downstream applications to define raw ingestion tables, transformation triggers, and analytical views.
_Avoid_: Template schema, global namespace

**Raw Layer (Bronze)**:
The ingestion tables that store incoming mutations and external data payloads in a 1:1, un-opinionated format before transformation.
_Avoid_: Staging cache, temporary tables

**Operational Layer (Silver)**:
The validated, deduplicated, and strongly-typed relational tables and views produced by database triggers and cleanups from the Raw Layer.
_Avoid_: Core domain, middle tier

**Analytical Layer (Gold)**:
The denormalized tables, materialized views, and joined views optimized for dashboard reads, aggregations, and metrics.
_Avoid_: Reporting database, data warehouse

**Materialized View Refresh Worker**:
The asynchronous background task in the server that refreshes gold analytical views concurrently without blocking client read requests.
_Avoid_: On-demand calculation, cron script

### Client Persistence & State

**Offline Response Mirror (`read_cache`)**:
The client-side local database store that mirrors server responses as an unparsed raw JSON fallback for offline presentation rendering.
_Avoid_: Client database, offline write store, read-through cache

**Mutation Queue (`mutation_outbox`)**:
The persistent client-side FIFO queue that buffers outgoing user actions while offline, dispatching them to the server upon reconnection without optimistic UI updates.
_Avoid_: Background sync, optimistic mutations

**Head-of-Line Blocking**:
The outbox safety mechanism that halts mutation queue processing immediately upon encountering an unrecoverable client error (`FAILED_FATAL`) to preserve causal dependency ordering across queued mutations.
_Avoid_: Best-effort drain, drop-and-continue, error skipping

**Queue Quiescence**:
The state reached when the client outbox has drained to zero pending items or halted in an error/paused state, triggering a single consolidated re-fetch of active screen queries.
_Avoid_: Per-mutation refresh, incremental UI sync

**Outbox Lock**:
The concurrency control mechanism (Web Locks API on Web, mutex/actor on mobile) that guarantees a single execution worker drains the persistent outbox across multiple tabs or windows.
_Avoid_: Concurrent dispatch, multi-worker draining

**Idempotency Key (`x-idempotency-key`)**:
The client-generated UUID attached to each `mutation_outbox` entry and sent in the `x-idempotency-key` header at dispatch time to prevent duplicate server-side execution on retries.
_Avoid_: Server-generated mutation ID, optional duplicate check

**Dead-Letter Recovery**:
The user-triggered recovery workflow surfaced on `FAILED_FATAL` (`4xx`) or `PAUSED` outbox halts, presenting `ErrorBody` details with **Discard Item** and **Clear All** actions.
_Avoid_: Automatic skip, silent drop, inline JSON editor

### Presentation Shells

**Presentation Shell (`ui/*`)**:
A decoupled client application target that contains zero business logic, domain validation, or database authority, fetching directly from the server when online, rendering from the local Offline Response Mirror when disconnected, and dispatching user actions to the Mutation Queue.
_Avoid_: Smart client, fat client

**Embedded Web Client (`ui/web`)**:
The static Client-Side Rendered (CSR) Solid 2.0 application compiled to static HTML, CSS, and JavaScript, embedded directly into the Axum server binary.
_Avoid_: SSR web app, dynamic web server

**Android Client (`ui/android`)**:
The Kotlin and Jetpack Compose presentation shell (`ui/android`) using `openapi-generator` (Retrofit + Moshi) and planned Jetpack Room local persistence.
_Avoid_: Shared multiplatform UI, Room domain entities

**Apple Client (`ui/apple`)**:
The Swift and SwiftUI presentation shell (`RigixCore`, `RigixUI`, `RigixApp`) using `swift-openapi-generator` and planned GRDB.swift local persistence.
_Avoid_: SwiftData, shredded CoreData models

**Desktop Shell (`ui/tauri`)**:
The planned Tauri desktop shell wrapping `ui/web/dist` (currently on hold pending Tauri v3 GA).
_Avoid_: Active platform target, separate web codebase

### Template Architecture & Scaffolding

**Template Profile**:
A predefined bundle of presentation shell targets (`default`, `minimal`, `full`, or `custom`) selected during Copier instantiation to determine which client platforms are generated.
_Avoid_: Build flavor, deployment configuration

**Target Directory Exclusion**:
The dynamic suppression of presentation shell directories (`ui/<target>/**`) and corresponding agent documentation (`docs/agents/targets/<target>.md`) in `copier.yml`'s `_exclude` list based on active template profile flags.
_Avoid_: Post-generation deletion, file purging

### Error Handling & Observability

**Server Response (`ServerResponse`)**:
The unified outcome of a server endpoint, yielding either a raw typed success payload (`ServerSuccess`) or a structured, coded error (`AppError`).
_Avoid_: Untyped JSON, inconsistent error envelopes

**App Error (`AppError`)**:
A granular, machine-readable server error with a unique searchable code, call-site origin, and human-safe message, logged at a single response boundary.
_Avoid_: Generic catch-all errors, silent error swallowing

**Request Correlation ID (`request_id`)**:
A unique identifier assigned to every incoming HTTP request, propagated through server logs and returned in response headers and error payloads.
_Avoid_: Uncorrelated logs, missing trace context

**Error Body & Code (`ErrorBody`, `ErrorCode`)**:
The structured JSON error payload (`code`, `message`, `request_id`, `origin`, `repair_guide`) returned on `4xx`/`5xx` responses, keyed by a `SCREAMING_SNAKE_CASE` `ErrorCode` documented in `docs/errors.md`.
_Avoid_: Ad-hoc error strings, untyped status messages

**Origin Identifier (`origin`)**:
A standardized `<SURFACE>.<LAYER>.<ACTION>.<DETAIL>` string (`SERVER` or `UI`) identifying the call-site of an `AppError` (included in debug builds, `null` in release responses, always logged server-side).
_Avoid_: Raw stack traces, file-path leaks

**Mandatory Client Headers (`ClientPlatform`, `ClientOs`)**:
The four required `/api/*` headers (`x-session-id`, `x-client-platform`, `x-client-os`, `x-client-version`) validated at the router boundary against the `ClientPlatform` and `ClientOs` enums defined in `docs/adr/0006-error-response-and-logging-standards.md` and `docs/specs/openapi.json`.
_Avoid_: Optional telemetry headers, unknown OS fallback
