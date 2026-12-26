# Offline Outbox & Cache Synchronization Specification

> **Status**: Approved (Not Yet Implemented) — client outbox workers and dead-letter UI are planned per `ADR-0004`.

## Problem Statement

When multi-platform clients operate offline or face intermittent connectivity, buffering user mutations into a persistent queue is essential to prevent data loss. However, replaying queued mutations without a rigorous sync contract risks cascading failures (if an early operation fails and downstream dependent actions execute against invalid server state), excessive network thrashing and UI jitter (if the client triggers re-fetches after every individual drained item), concurrency races across multiple browser tabs, and credential expiration failures from replaying stale tokens.

## Solution

Rigix establishes a strict, server-authoritative offline mutation synchronization and cache revalidation contract. The outbox processor executes sequentially in Head-of-Line (HoL) order, halting immediately on unrecoverable `4xx` client errors to protect causal integrity. Transient network or `5xx` errors are bounded by a 5-attempt exponential backoff curve with full jitter before pausing. Multi-window concurrency is controlled via the native Web Locks API on Web and singleton workers on mobile. Query invalidation is debounced until Queue Quiescence, while active background sync is displayed via a dedicated status indicator with a simple dead-letter discard/clear recovery interface.

## User Stories

1. As an offline user, I want queued mutations processed strictly in chronological order so that dependent operations execute against valid server state.
2. As an application user, I want a visible sync indicator during background synchronization and a recovery dialog (`Discard Item` / `Clear All`) if a `4xx` validation error halts the queue.
3. As a mobile or web user, I want transient network or `5xx` errors retried automatically up to 5 times with jittered exponential backoff before pausing, conserving battery and data.
4. As a multi-tab web user, I want outbox drainage mutually excluded across tabs and auth tokens bound dynamically at dispatch time rather than persisted on disk.

## Implementation Decisions

- **Queue Lifecycle & State Transitions**:
  - `PENDING`: Newly buffered mutation awaiting dispatch.
  - `IN_FLIGHT`: Mutation currently in transit over the network.
  - `COMPLETED`: Successfully executed by server (2xx status); removed from active `mutation_outbox`.
  - `FAILED_RETRYABLE`: Transient failure (network disconnect or 5xx status); `retry_count` incremented.
  - `FAILED_FATAL`: Client error (4xx status); triggers Head-of-Line queue halt.
  - `PAUSED`: State entered after 5 consecutive transient failures; requires manual user retry.
- **Head-of-Line (HoL) Blocking**: The outbox worker never skips a failing item. An unrecoverable `FAILED_FATAL` status halts subsequent items at `PENDING` until user intervention.
- **Retry Policy & Jitter Equation**:
  - Exponential backoff with full jitter (`retry_count` is `0`-indexed before incrementing on failure): `delay = uniform_random(0, min(30000, 1000 * 2^retry_count))` ms.
  - Maximum retry limit: 5 attempts. Exceeding limit transitions queue to `PAUSED`.
- **Quiescence-Driven Cache Sync**:
  - While outbox has items draining, individual screen query re-fetches are suppressed.
  - A global non-blocking sync spinner indicates background processing.
  - Reaching **Queue Quiescence** (queue count = 0 or queue halts in `FAILED_FATAL`/`PAUSED`) triggers a consolidated re-fetch of active screen queries from the backend.
- **Dead-Letter Recovery UI**:
  - On `FAILED_FATAL`, sync indicator turns to error state.
  - Clicking indicator opens modal card displaying HTTP status, endpoint, and `ErrorBody` response (`docs/adr/0006-error-response-and-logging-standards.md` §1 and `docs/specs/openapi.json`).
  - User options: "Discard Item" (evicts head item, resumes queue) or "Clear All".
- **Multi-Instance Mutual Exclusion**:
  - Web: Native Web Locks API (`navigator.locks.request('rigix_outbox_drain', ...)`). Secondary tabs act as observers.
  - Android, Apple: Single-instance background worker with in-memory Mutex.
- **Dynamic Auth & Header Binding**:
  - `mutation_outbox` persists zero auth or session headers (see `docs/adr/0003-client-local-storage-and-outbox.md` for the full 8-column schema).
  - Connection manager re-authenticates before queue processing begins.
  - Dispatcher injects `Authorization: Bearer <token>`, `x-idempotency-key: <UUID>`, `Content-Type: application/json`, and the mandatory client headers (`x-session-id`, `x-client-platform`, `x-client-os`, `x-client-version`) per `docs/adr/0006-error-response-and-logging-standards.md` §2 and `docs/specs/openapi.json` dynamically.

## Testing Decisions

- **Good Test Definition**: Tests verify queue lifecycle transitions, strict sequential ordering, backoff delays, Web Locks exclusivity, and quiescence cache sync events against mock HTTP server handlers without mocking internal storage drivers.
- **Modules Tested**:
  - Outbox worker: verifies sequential FIFO execution and dynamic header injection.
  - Error classifier: verifies 4xx transitions to `FAILED_FATAL` and halts the queue.
  - Retry scheduler: verifies backoff calculation, full jitter bounds, and 5-attempt `PAUSED` escalation.
  - Quiescence coordinator: verifies re-fetch suppression during draining and single consolidated fetch on quiescence.
  - Web Lock manager: verifies secondary tabs wait and do not execute concurrent dispatches.
- **Prior Art**: Unit and integration test suites using mock HTTP interceptors and synthetic IndexedDB / SQLite test instances.

## Out of Scope

- Optimistic UI state updates prior to server confirmation.
- Client-side conflict resolution or two-way operational transforms (server is SSOT).
- In-place JSON payload editing within the client UI for failed mutations.
- Multi-part or binary file uploads through the outbox queue in v1 (JSON REST only).

## Further Notes

- Implements the architectural decisions recorded in `docs/adr/0004-offline-outbox-and-cache-sync-contract.md`.
- Complements the client storage engine definitions in `docs/adr/0003-client-local-storage-and-outbox.md` and `docs/specs/client-storage.md`.
