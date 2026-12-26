# 0004: Offline FIFO Request Outbox & Cache Sync Contract

## Status
Approved (Not Yet Implemented)

## Context
In ADR-0003, Rigix standardized client persistence engines (Room, GRDB, IndexedDB) and established baseline schemas for the offline response mirror (`read_cache`) and sequential FIFO queue (`mutation_outbox`). However, the exact runtime contract for draining offline mutations, handling unrecoverable client errors versus transient outages, synchronizing UI state without optimistic drift, and managing multi-tab concurrency remained unspecified.

Client offline queue processing faces specific architectural challenges:
1. **Cascading Failure & Queue Poisoning**: Mutations enqueued offline are frequently causally related (e.g. creating a parent resource followed by child updates). Dropping a failed mutation and continuing risks executing subsequent actions against invalid server states.
2. **Cache Synchronization & UI Thrashing**: Triggering individual screen re-fetches for every drained item during a reconnection burst causes high network overhead and visible layout flicker.
3. **Multi-Window Concurrency**: On Web, multiple browser tabs opening the same IndexedDB database simultaneously can dispatch requests out-of-order if mutual exclusion is absent.
4. **Credential Expiration**: Storing static HTTP authorization headers in SQLite or IndexedDB leaks bearer tokens into unencrypted storage and risks replaying expired tokens after long offline periods.

## Decision

1. **Head-of-Line (HoL) Blocking & State Transitions**:
   - The FIFO queue processes items strictly in ascending `id` order, one item at a time (`PENDING -> IN_FLIGHT -> COMPLETED` on 2xx deletes the item; `FAILED_FATAL` on 4xx halts the queue; `FAILED_RETRYABLE` on 5xx/network loss increments `retry_count`).

2. **Finite Transient Retry Policy**:
   - Transient failures retry with truncated exponential backoff and full jitter up to a bounded retry limit, then transition to `PAUSED` requiring manual retry (formula and constants live in `docs/specs/outbox-sync.md` §Implementation Decisions).

3. **Quiescence-Driven Cache Synchronization & Transparent UI**:
   - While draining, screen query re-fetches are debounced behind a non-blocking sync indicator until **Queue Quiescence** (`0` pending items or `FAILED_FATAL`/`PAUSED` halt), triggering one consolidated re-fetch with zero optimistic UI drift.

4. **Dead-Letter Recovery Workflow**:
   - Clicking the sync error indicator opens a read-only recovery card (`docs/adr/0006-error-response-and-logging-standards.md` §1 `ErrorBody` and `docs/specs/openapi.json`) offering head-item eviction or full queue clear (`docs/specs/outbox-sync.md` §Implementation Decisions).

5. **Multi-Instance Mutual Exclusion**:
   - Web guards drainage with the **Web Locks API** (secondary tabs act as observers); Android and Apple use singleton workers with an in-memory Mutex / Actor (`docs/specs/outbox-sync.md` §Implementation Decisions).

6. **Dynamic Authentication Binding**:
   - `mutation_outbox` persists zero authorization headers; the dispatcher binds auth and mandatory client headers dynamically at dispatch time per `docs/specs/outbox-sync.md` (`Dynamic Auth & Header Binding`) and `docs/adr/0006-error-response-and-logging-standards.md` §2.

## Consequences

- Absolute causal integrity: dependent offline operations never execute out-of-order or against corrupted states.
- Clean presentation shells: frontend code remains 100% decoupled from domain schema repairing or relational mapping.
- Minimal battery and network utilization: debounced quiescence re-fetching prevents UI thrashing and excessive server requests.
- Secure credential management: sensitive bearer tokens are never written to disk within the mutation queue.
- User visibility: the background sync indicator ensures users are immediately aware of pending sync and halts.
