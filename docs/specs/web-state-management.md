# SolidJS / Solid 2.0 State Management Architecture for Rigix

State management specification for `ui/web` (see [web.md](../agents/targets/web.md)).

## 1. SolidJS / Solid 2.0 State Scoping Rules

### 1.1 Scoping & Owner-Tree Lifecycle

Per [SolidJS Context & Scaling State docs](https://docs.solidjs.com/concepts/context), bind every shared domain (`Auth`, `Health`, `Outbox`) to a component-tree `<DomainProvider>` (`createContext` + `createStore` + `use<Domain>()`), never a detached module-level `createRoot` singleton:
- **Scope**: Component-local (`createSignal`/`createStore`) for single-component state; props for nearby siblings; route-level `<FeatureProvider>` for route-scoped workflows; root `<DomainProvider>` in `<AppProviders>` for app-wide domains.
- **Owner-Tree Cleanup**: Binding stores, timers, and `window` listeners to a `<DomainProvider>` ensures deterministic disposal when a component or Vitest test unmounts.
- **Dependency Injection**: Domain providers accept dependencies via props (e.g., `<HealthProvider pollIntervalMs={...}>`), keeping Vitest tests isolated without global module mocking.

### 1.2 Local Component State vs. Shared Context Stores vs. Data-Grid State

| State Category | Primitive / Pattern | Examples in Rigix |
| :--- | :--- | :--- |
| **Ephemeral UI / Component-Local** | `createSignal` / `createStore` | Native `<dialog>` open state, `popover="auto"` state, form input drafts, hover/selection |
| **Tabular Data-Grid State** | `@tanstack/solid-table` (`createSolidTable`) | Sorting, filtering, pagination, column visibility inside a grid component |
| **Feature / Route-Scoped Shared** | Route-level `<FeatureProvider>` | Multi-widget dashboard time-range brush shared across sibling ECharts components |
| **App-Wide Domain State** | Root `<DomainProvider>` in `<AppProviders>` | Auth/Session, Health polling, Offline `mutation_outbox` & `read_cache` coordination |

### 1.3 Context & Reactivity Rules

- **Calling `useContext` outside a reactive root**: `useContext` must be called during component setup (synchronously), never inside async callbacks or event handlers.
- **Passing static snapshots into Context**: Always pass the reactive `store` object, signal accessors, or action functions—never destructured primitive values—into `<Context value={...}>`.
- **Missing provider guard**: Solid 2.0 default-less `createContext<T>()` throws `ContextNotFoundError` directly inside `useContext` when rendered outside its provider (see `ui/web/src/api/HealthProvider.tsx`), so `use<Domain>()` hooks return `useContext(DomainContext)` directly without `undefined` checks.

## 2. Provider Composition & Dependency Ordering

### 2.1 Avoiding Provider Nesting Boilerplate (`<AppProviders>`)

Rather than nesting 5+ providers directly in `App.tsx`, compose them in a single `<AppProviders>` component (planned). Because Solid providers execute top-down, **outer providers are available to inner providers**, establishing a clean, compile-time-enforced dependency DAG:

```
<AuthProvider>                 // 1. Session, JWT/platform secure storage, auth state
  <ApiClientProvider>          // 2. Typed fetch/Kubb client (reads auth token/headers)
    <HealthProvider>           // 3. Polls GET /api/health, tracks online/offline/clock_error
      <OutboxProvider>         // 4. IndexedDB read_cache + FIFO mutation_outbox (drains on healthy)
        {props.children}       // 5. Router & feature/route-scoped providers
      </OutboxProvider>
    </HealthProvider>
  </ApiClientProvider>
</AuthProvider>
```

### 2.2 Why This Order Matters

1. **`AuthProvider` → `ApiClientProvider`**: The `ApiClient` (Kubb `fetch` wrapper) needs access to current session credentials/headers and must notify `AuthProvider` on `401 Unauthorized` responses.
2. **`ApiClientProvider` → `HealthProvider`**: `<HealthProvider>` consumes `useApiClient()` to call `client.request({ method: 'GET', url: '/api/health' }, healthResponseSchema)`.
3. **`HealthProvider` → `OutboxProvider`**: `<OutboxProvider>` consumes `useHealth().state.status` to coordinate drain timing (see §3.3).

## 3. Concrete Domain Designs (Aligned with Rigix ADRs & Specs)

### 3.1 Auth (`<AuthProvider>` + `useAuth()`)

Aligned with [0003-client-local-storage-and-outbox.md](../adr/0003-client-local-storage-and-outbox.md) and [client-storage.md](client-storage.md):
- **Security boundary**: Sensitive JWT/session tokens live in secure browser session handling—never in `read_cache` or `mutation_outbox`.
- **Store shape**: `status: 'initializing' | 'authenticated' | 'unauthenticated'`, `user`, `error`, plus actions (`login`, `logout`, `refreshSession`).

### 3.2 Health (`<HealthProvider>` + `useHealth()`)

Aligned with [HealthProvider.tsx](../../ui/web/src/api/HealthProvider.tsx), [ApiClientProvider.tsx](../../ui/web/src/api/ApiClientProvider.tsx), [error.ts](../../ui/web/src/api/error.ts), [0002-solid-web-csr.md](../adr/0002-solid-web-csr.md), and [web-ui.md](web-ui.md) (see `HealthStatus` and `HealthState` in [HealthProvider.tsx](../../ui/web/src/api/HealthProvider.tsx) for the reactive store shape):

#### Error Classification Matrix

| Thrown Error (`ui/web/src/api/error.ts`) | `HealthStatus` | Meaning & UI / Outbox Action |
| :--- | :--- | :--- |
| `NetworkError` | `'offline'` | Transport unreachable (`status: 0`). Pause `mutation_outbox` dispatch; serve views from IndexedDB `read_cache` fallback. |
| `SystemTimeError` | `'clock_error'` | Server clock fault (`SYSTEM_TIME_ERROR`). Server is reachable, but timestamps are untrustworthy; surface `repairGuide` banner (planned) and hold time-sensitive outbox writes (planned). |
| `TimestampOverflowError` | `'clock_error'` | Server timestamp overflow (`TIMESTAMP_OVERFLOW`). Surface `repairGuide` banner (planned); do not treat as network offline. |
| `ServerApiError` / `HttpError` / `InvalidJsonError` | `'degraded'` | Server returned an unexpected/non-2xx response. Surface degraded indicator, and let `mutation_outbox` apply retry/fatal rules. |

#### Lifecycle, Polling & Browser Events (`createEffect`)

1. **Initial & Interval Polling**: `createEffect` triggers an immediate `checkNow()` and starts `setInterval(checkNow, pollIntervalMs)` (default `30_000` ms, configurable via props for testing); its returned cleanup function clears the timer (`AbortController` request cancellation is planned).
2. **Browser `online` / `offline` Events**:
   - `window.addEventListener('online', handleOnline)`: immediately calls `checkNow()` to verify actual server reachability before marking `'healthy'`.
   - `window.addEventListener('offline', handleOffline)`: sets `status: 'offline'` immediately without waiting for the next poll tick.
3. **Browser `visibilitychange` Event (Planned)**: When `document.visibilityState === 'visible'`, trigger an immediate `checkNow()` so stale tabs reconcile server truth upon focus.
4. **Cleanup**: `window` listeners are removed in the `createEffect` cleanup function.

### 3.3 Offline Outbox & Read Cache (`<OutboxProvider>` + `useOutbox()`)

Aligned with [0003-client-local-storage-and-outbox.md](../adr/0003-client-local-storage-and-outbox.md), [client-storage.md](client-storage.md), and [outbox-sync.md](outbox-sync.md):
- **Health-Driven Drain**: A `createEffect` inside `<OutboxProvider>` watches `useHealth().state.status` and triggers sequential FIFO draining of `mutation_outbox` when transitioning to `'healthy'` (pausing on `'offline'` or `'clock_error'`).
- **Reactive Status Only**: `<OutboxProvider>` exposes reactive queue counts (`pendingCount`, `fatalItem`) for status badges/banners without optimistic UI drift.

## 4. Testing Strategy (`@solidjs/web` + Vitest)

Per [web-ui.md](web-ui.md), tests must verify **user-observable behavior** against rendered DOM elements rather than inspecting internal signal graphs:

- **Test Isolation**: Because each `<DomainProvider>` binds its `createStore`, timers, and listeners to the component owner tree (see §1.1), each Vitest test can mount `<ApiClientProvider client={mockClient}><HealthProvider pollIntervalMs={...}>` (or `<AppProviders>`) via `@solidjs/web`'s `render()` and call the returned `dispose()` in `afterEach`—guaranteeing zero leaked timers or `window` listeners across tests.
- **Key Test Cases**:
  1. **Initial healthy poll**: Mock `client.request` resolving → rendered consumer displays `'healthy'` and server timestamp.
  2. **Clock error distinction**: Mock `client.request` rejecting with `SystemTimeError` or `TimestampOverflowError` → rendered consumer displays `'clock_error'` and `repairGuide` (not `'offline'`).
  3. **Network failure & `online`/`offline` events**: Mock `client.request` rejecting with `NetworkError` → displays `'offline'`; dispatching `window.dispatchEvent(new Event('online'))` triggers an immediate `checkNow()` re-poll.
  4. **Visibility reconciliation (Planned)**: Dispatching `visibilitychange` with `document.visibilityState = 'visible'` triggers `checkNow()`.
  5. **Outbox drain on reconnect**: Transitioning `HealthStatus` from `'offline'` to `'healthy'` triggers sequential FIFO `mutation_outbox` dispatch; `4xx` halts at `FAILED_FATAL`.
  6. **Cleanup on unmount**: Unmounting via `dispose()` clears polling intervals and removes `window`/`document` listeners (verifiable with `vi.useFakeTimers()`).
