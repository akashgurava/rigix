# SolidJS / Solid 2.0 State Management Architecture for Rigix

## Executive Summary

Rigix's `ui/web` client (Solid `^2.0.4`, `@solidjs/web` `^2.0.4`, TypeScript strict, Vite) is a pure Client-Side Rendered (CSR) SPA bundled identically for Axum static embedding and Tauri 2.0 (`frontendDist: "../../web/dist"`). As Rigix scales across **Auth/Session**, **Health**, **Offline Outbox / Read Cache**, and **Feature/UI** domains, the recommended state architecture is **domain-scoped Context + Store providers** (`createContext` / `useContext` + `createStore`) composed in a single `<AppProviders>` root, paired with **local component state** (`createSignal` / `createStore`) and **library-managed local state** (`@tanstack/solid-table`)—**not** a single monolithic global store or detached module-level `createRoot` singletons.

---

## 1. Primary-Source SolidJS / Solid 2.0 Principles

### 1.1 The State-Scaling Decision Tree

Per [SolidJS Context & Scaling State docs](https://docs.solidjs.com/concepts/context):

1. **Read and written by one component?** → Use a local `createSignal` or `createStore` inside that component.
2. **Shared by nearby sibling/child components?** → Lift the signal/store to their common parent and pass via props.
3. **Shared across distant subtrees or app-wide?** → Wrap the subtree (or `App`) in a domain-scoped Provider using `createContext` + `createStore`, and consume it via a typed `use<Domain>()` hook calling `useContext`.

### 1.2 Domain-Scoped Contexts vs. a Single Monolithic Global Store

SolidJS favors **multiple domain-scoped Context + Store providers** over a single global store or module-level singleton for four architectural reasons:

1. **Owner-Tree Lifecycle & Automatic Cleanup**:
   - Solid relies on an **owner tree** to automatically dispose computations, `createEffect`s, and `onCleanup` callbacks when a component unmounts.
   - Detached module-level `createRoot` singletons have **no automatic disposal**—timers (`setInterval`), `window`/`document` listeners (`online`, `offline`, `visibilitychange`), and `AbortController`s outlive component trees and leak across Vitest test cases.
   - Binding each domain's `createStore` to a `<DomainProvider>` ensures all side effects are torn down cleanly on unmount.
2. **Zero Re-Render Overhead**:
   - Unlike React Context, Solid's `useContext` does **not** re-render consumer components when store properties change. Component functions execute once on mount, and JSX expressions subscribe fine-grainedly to the exact leaf properties they read.
   - Splitting into `<AuthProvider>`, `<HealthProvider>`, `<OutboxProvider>`, etc., incurs **zero** runtime re-render penalty while keeping each domain's state, actions, and invariants encapsulated.
3. **Explicit Dependency Injection & Testability**:
   - Domain providers accept dependencies via props (e.g., `<HealthProvider client={apiClient} pollIntervalMs={30_000}>`), making Vitest component tests deterministic and isolated without global module mocking.
4. **Independent Lifecycles & Route Scoping**:
   - App-wide domains (Auth, Health, Outbox) live at the root, while feature-specific state (e.g., a dashboard filter bar or modal workflow) can be scoped to a route or layout subtree and disposed automatically when the user navigates away.

### 1.3 Local Component State vs. Shared Context Stores vs. Data-Grid State

| State Category | Primitive / Pattern | Examples in Rigix |
| :--- | :--- | :--- |
| **Ephemeral UI / Component-Local** | `createSignal` / `createStore` | Native `<dialog>` open state, `popover="auto"` state, form input drafts, hover/selection |
| **Tabular Data-Grid State** | `@tanstack/solid-table` (`createSolidTable`) | Sorting, filtering, pagination, column visibility inside a grid component |
| **Feature / Route-Scoped Shared** | Route-level `<FeatureProvider>` | Multi-widget dashboard time-range brush shared across sibling ECharts components |
| **App-Wide Domain State** | Root `<DomainProvider>` in `<AppProviders>` | Auth/Session, Health polling, Offline `mutation_outbox` & `read_cache` coordination |

### 1.4 Common Pitfalls to Avoid

- **Calling `useContext` outside a reactive root**: `useContext` must be called during component setup (synchronously), never inside async callbacks or event handlers.
- **Passing static snapshots into Context**: Always pass the reactive `store` object, signal accessors, or action functions—never destructured primitive values—into `<Context.Provider value={...}>`.
- **Missing provider guard**: Every `use<Domain>()` hook should throw a clear error if `useContext` returns `undefined`, preventing silent failures when a component renders outside its provider.

---

## 2. Provider Composition & Dependency Ordering

### 2.1 Avoiding Provider Nesting Boilerplate (`<AppProviders>`)

Rather than nesting 5+ providers directly in `App.tsx`, compose them in a single `ui/web/src/providers/AppProviders.tsx` component. Because Solid providers execute top-down, **outer providers are available to inner providers**, establishing a clean, compile-time-enforced dependency DAG:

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
2. **`ApiClientProvider` → `HealthProvider`**: `<HealthProvider>` consumes `useApiClient()` to call `fetchHealth(client)`.
3. **`HealthProvider` → `OutboxProvider`**: `<OutboxProvider>` watches `useHealth().state.status` via `createEffect`. When `status` transitions to `'healthy'`, it triggers sequential FIFO draining of `mutation_outbox`; when `'offline'` or `'clock_error'`, it pauses dispatch.

---

## 3. Concrete Domain Designs (Aligned with Rigix ADRs & Specs)

### 3.1 Auth (`<AuthProvider>` + `useAuth()`)

Aligned with `docs/adr/0003-client-local-storage-and-outbox.md` and `docs/specs/client-storage.md`:
- **Security boundary**: Sensitive JWT/session tokens live in platform-native secure storage (Keychain/Keystore/SecureStorage in Tauri, or secure session handling in web)—never in `read_cache` or `mutation_outbox`.
- **Store shape**: `status: 'initializing' | 'authenticated' | 'unauthenticated'`, `user`, `error`, plus actions (`login`, `logout`, `refreshSession`).

### 3.2 Health (`<HealthProvider>` + `useHealth()`)

Aligned with `ui/web/src/api/HealthProvider.tsx`, `ui/web/src/api/ApiClientProvider.tsx`, `ui/web/src/api/error.ts`, `docs/adr/0002-solid-web-csr-and-tauri.md`, and `docs/specs/web-ui.md`:

#### State Model (`createStore`)

```ts
export type HealthStatus =
  | 'initializing'
  | 'healthy'
  | 'offline'
  | 'clock_error'
  | 'degraded';

export interface HealthState {
  status: HealthStatus;
  isOnline: boolean;
  isPolling: boolean;
  lastCheckedAt: number | null;
  lastHealthyAt: number | null;
  serverTimestamp: string | null;
  error: {
    kind: 'network' | 'system_time' | 'timestamp_overflow' | 'api';
    code: string;
    message: string;
    repairGuide: string | null;
  } | null;
}
```

#### Error Classification Matrix

| Thrown Error (`ui/web/src/api/error.ts`) | `HealthStatus` | Meaning & UI / Outbox Action |
| :--- | :--- | :--- |
| `NetworkError` | `'offline'` | Transport unreachable (`status: 0`). Pause `mutation_outbox` dispatch; serve views from IndexedDB `read_cache` fallback. |
| `SystemTimeError` | `'clock_error'` | Server clock fault (`SYSTEM_TIME_ERROR`). Server is reachable, but timestamps are untrustworthy; surface `repairGuide` banner and hold time-sensitive outbox writes. |
| `TimestampOverflowError` | `'clock_error'` | Server timestamp overflow (`TIMESTAMP_OVERFLOW`). Surface `repairGuide` banner; do not treat as network offline. |
| `ServerApiError` / `HttpError` / `InvalidJsonError` | `'degraded'` | Server returned an unexpected/non-2xx response. Keep `isOnline` true if `navigator.onLine`, surface degraded indicator, and let `mutation_outbox` apply retry/fatal rules. |

#### Lifecycle, Polling & Browser Events (`onMount` / `onCleanup`)

1. **Initial & Interval Polling**: `onMount` triggers an immediate `checkHealth()` and starts `setInterval(checkHealth, pollIntervalMs)` (default `30_000` ms, configurable via props for testing). `onCleanup` clears the timer and aborts any active `AbortController`.
2. **Browser `online` / `offline` Events**:
   - `window.addEventListener('online', handleOnline)`: sets `isOnline: true` and immediately calls `checkHealth()` to verify actual server reachability before marking `'healthy'`.
   - `window.addEventListener('offline', handleOffline)`: sets `isOnline: false` and `status: 'offline'` immediately without waiting for the next poll tick.
3. **Browser `visibilitychange` Event**: When `document.visibilityState === 'visible'`, triggers an immediate `checkHealth()` so stale tabs or Tauri windows reconcile server truth upon focus.
4. **Cleanup**: All `window` and `document` listeners are removed in `onCleanup`.

### 3.3 Offline Outbox & Read Cache (`<OutboxProvider>` + `useOutbox()`)

Aligned with `docs/adr/0003-client-local-storage-and-outbox.md` and `docs/specs/client-storage.md`:

- **Authoritative SSOT**: When online, UI components fetch directly from the server. Successful responses mirror raw unparsed OpenAPI JSON payloads to IndexedDB `read_cache` (keyed by normalized `endpoint_url`) strictly as an offline fallback.
- **FIFO `mutation_outbox`**:
  - Offline mutations enqueue in IndexedDB `mutation_outbox` with `idempotency_key` (UUID sent in `x-idempotency-key`), `endpoint`, `method`, `payload`, `created_at`, `retry_count`, and `status` (`PENDING`, `IN_FLIGHT`, `FAILED_RETRYABLE`, `FAILED_FATAL`).
  - A `createEffect` inside `<OutboxProvider>` watches `useHealth().state.status`. When transitioning to `'healthy'`, it drains `PENDING` / `FAILED_RETRYABLE` items sequentially in FIFO order.
  - `4xx` responses transition the head item to `FAILED_FATAL` and halt the queue (Head-of-Line Blocking) until the user discards or clears it; `5xx` / network errors retry with exponential backoff + jitter.
- **No Optimistic UI Drift**: `<OutboxProvider>` exposes reactive queue counts (`pendingCount`, `fatalItem`) for status badges/banners, while domain views strictly reflect server truth or `read_cache` fallback.

### 3.4 Future Feature & UI Stores

- **Route-Scoped Providers**: Complex views (e.g., a multi-chart analytics workspace) should mount a local `<WorkspaceFilterProvider>` at the route level so filters/brush ranges are shared among sibling ECharts components and automatically disposed on route exit.
- **Component-Local & Grid State**: Keep `<dialog>` / `popover="auto"` state in local `createSignal`s, and keep table sorting/filtering/pagination in `@tanstack/solid-table` (`createSolidTable`) local to the grid component.

---

## 4. Testing Strategy (`@solidjs/web` + Vitest)

Per `docs/specs/web-ui.md`, tests must verify **user-observable behavior** against rendered DOM elements rather than inspecting internal signal graphs:

- **Test Isolation**: Because each `<DomainProvider>` binds its `createStore`, timers, and listeners to the component owner tree (with no module-level `createRoot` singleton), each Vitest test can mount `<HealthProvider client={mockClient} pollIntervalMs={...}>` (or `<AppProviders>`) via `@solidjs/web`'s `render()` and call the returned `dispose()` in `afterEach`—guaranteeing zero leaked timers or `window` listeners across tests.
- **Key Test Cases**:
  1. **Initial healthy poll**: Mock `fetchHealth` resolving → rendered consumer displays `'healthy'` and server timestamp.
  2. **Clock error distinction**: Mock `fetchHealth` rejecting with `SystemTimeError` or `TimestampOverflowError` → rendered consumer displays `'clock_error'` and `repairGuide` (not `'offline'`).
  3. **Network failure & `online`/`offline` events**: Mock `fetchHealth` rejecting with `NetworkError` → displays `'offline'`; dispatching `window.dispatchEvent(new Event('online'))` triggers an immediate re-poll.
  4. **Visibility reconciliation**: Dispatching `visibilitychange` with `document.visibilityState = 'visible'` triggers `fetchHealth`.
  5. **Outbox drain on reconnect**: Transitioning `HealthStatus` from `'offline'` to `'healthy'` triggers sequential FIFO `mutation_outbox` dispatch; `4xx` halts at `FAILED_FATAL`.
  6. **Cleanup on unmount**: Unmounting via `dispose()` clears polling intervals and removes `window`/`document` listeners (verifiable with `vi.useFakeTimers()`).
