# Client Local Storage & Outbox Specification

> **Status**: Approved (Not Yet Implemented) — `idb`, Room, and GRDB local storage engines are planned per `ADR-0003`.

## Problem Statement

Mobile, desktop, and web users using multi-platform applications experience network drops and intermittent connectivity. Without reliable local persistence, users face blank loading screens or lost actions. However, traditional client-side offline architectures introduce complex caching interceptors, optimistic state drift, and brittle ORM entity-shredding that diverge from backend API contracts and violate the server's Single Source of Truth (SSOT).

## Solution

Rigix implements a decoupled, presentation-only local persistence architecture. Clients maintain an offline response fallback cache (`read_cache`) that stores unparsed raw OpenAPI JSON envelopes to guarantee graceful offline fallback without ORM shredding, paired with a persistent sequential FIFO Mutation Queue (`mutation_outbox`) with UUID idempotency keys that dispatches queued mutations in strict order upon reconnection without optimistic UI drift.

## User Stories

1. As a mobile or desktop user, I want previously viewed screens to load instantly from local cache when disconnected, so that I never see blank screens during network outages.
2. As an offline user, I want my actions (creations, edits, deletions) saved locally in an outbox queue, so that my actions are never lost when I lose internet connectivity.
3. As a security-conscious user, I want sensitive JWT tokens kept in platform-native secure storage (Apple Keychain, Android Keystore, and `HttpOnly` cookies / in-memory token for Web CSR), so that credentials are protected by OS-level and browser-safe boundaries.
4. As a web user, I want local storage implemented via IndexedDB without main-thread blocking, so that caching operations do not cause UI frame drops.

## Implementation Decisions

- **Storage Engines, OpenAPI Codegen & Security Sandboxing**: Standardized per `docs/adr/0003-client-local-storage-and-outbox.md` §Decision.
- **Standardized Schemas**:
  - `read_cache`: Stores the latest server response per normalized endpoint URL with a timestamp for offline fallback.
  - `mutation_outbox`: Stores sequential user actions with monotonically increasing auto-increment ID, client-generated UUID idempotency key, target endpoint, HTTP method, raw JSON payload, creation timestamp, retry count, and status.
- **Mutation Status State Machine**: Uses the 6-state lifecycle (`PENDING`, `IN_FLIGHT`, `COMPLETED`, `FAILED_RETRYABLE`, `FAILED_FATAL`, `PAUSED`) defined in `docs/specs/outbox-sync.md` §Implementation Decisions (`ADR-0004`).
- **Transparent Online Execution**: When online, client UI fetches directly from the server without intermediate caching interceptors. Successful responses mirror to `read_cache` strictly as an offline fallback.

## Testing Decisions

- **Good Test Definition**: Good client storage tests verify `read_cache` and `mutation_outbox` persistence, FIFO ordering, and idempotency key storage under simulated online and offline states without testing underlying SQLite or IndexedDB driver internals (retry and fatal dispatch tests live in `docs/specs/outbox-sync.md`).
- **Modules Tested**:
  - `read_cache` store: verifies write-on-success and offline fallback retrieval.
  - `mutation_outbox` queue: verifies persistence, strict FIFO sequence ordering, and UUID idempotency key storage.
- **Prior Art**: Unit tests utilizing mock HTTP client handlers simulating intermittent connectivity and status responses.

## Out of Scope

- Optimistic UI updates while offline (UI state strictly mirrors server truth).
- Client-side distributed conflict resolution or CRDT syncing.
- Full-database encryption for non-sensitive cached analytical records.
- Stale-While-Revalidate (SWR) revalidation interceptors (deferred to future offline optimization milestones).

## Further Notes

- Implements the architectural decisions recorded in `docs/adr/0003-client-local-storage-and-outbox.md` and `docs/adr/0004-offline-outbox-and-cache-sync-contract.md`.
- Operational synchronization details, retry backoff algorithms, and error recovery contracts are detailed in `docs/specs/outbox-sync.md`.
