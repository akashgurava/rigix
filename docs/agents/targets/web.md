# Target Agent Guidelines: Web Client (`ui/web`)

## Framework & Toolchain
- **Runtime**: Node.js `v26.13.1` (LTS) via `fnm` + `pnpm`. In non-interactive agent shells, run `eval "$(fnm env)"` before `node`/`pnpm` commands so the `fnm` Node 26 toolchain is active.
- **Stack**:
  - Solid 2.0 (`solid-js` `2.0.4`, `@solidjs/web` `2.0.4`)
  - TypeScript `7.0.2` (Strict)
  - Vite `8.4.0` (`vite-plugin-solid` `3.0.0-next.27`) with Oxc compiler
  - Tailwind CSS `4.1.4` (`@tailwindcss/vite`)
  - Vitest `5.1.2`
- **Contract**: Derive all DTO interfaces directly from backend `openapi.json` via `openapi-typescript`.
- **Status**: **Mandatory Core Target** (compiled static CSR assets embedded directly in Axum server binary).

## Persistence & State
- **Storage**: IndexedDB via `idb`.
- **Offline Mirror**: `read_cache` table (unparsed raw JSON envelopes).
- **FIFO Outbox**: `mutation_outbox` table with 8 standard columns.
- **Concurrency**: Native Web Locks API (`navigator.locks.request('rigix_outbox_drain', ...)`).

## UI Primitives & Visualizations
- **Primitives**: Zero third-party component libraries. Use native HTML5 `<dialog>` and `popover="auto"`.
- **Charts**: Declarative typed JSX wrappers over Apache ECharts (HTML5 Canvas/WebGL).
