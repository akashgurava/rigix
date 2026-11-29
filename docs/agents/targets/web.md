# Target Agent Guidelines: Web Client (`ui/web`)

## Framework & Toolchain
- **Runtime**: Node.js `v26.13.1` (LTS) via `fnm` + `pnpm`. In non-interactive agent shells, run `eval "$(fnm env)"` before `node`/`pnpm` commands so the `fnm` Node 26 toolchain is active.
- **Stack**: Solid 2.0 (`solid-js`, `@solidjs/web`), TypeScript (Strict), Vite (Oxc compiler), Tailwind CSS v4 (`@tailwindcss/vite`), Vitest (see `ui/web/package.json` for exact versions).
- **Dev Server & Commands**: Vite serves on port `8978` with `/api` proxied to `http://localhost:8977` (`ui/web/vite.config.ts`). Run `pnpm --filter web test`, `pnpm --filter web typecheck`, and `pnpm --filter web build` (outputs to `ui/web/dist`).
- **Status**: **Mandatory Core Target** (`ui/web/` scaffolded; `openapi-typescript`, `idb`, Apache ECharts, TanStack Table, and Axum `rust-embed` static embedding are planned target contracts).

## Target Architecture Contracts
- **Contract**: Derive DTO interfaces from `docs/specs/openapi.json` via `openapi-typescript` + `openapi-fetch`.
- **Persistence & State**: IndexedDB via `idb` implementing `read_cache`, `mutation_outbox`, and `navigator.locks.request('rigix_outbox_drain', ...)` per `docs/specs/client-storage.md` and `docs/specs/outbox-sync.md`.
- **UI Primitives & Visualizations**: Native HTML5 `<dialog>`, `popover="auto"`, and `<details>` without third-party component libraries; declarative typed JSX wrappers over Apache ECharts (Canvas/WebGL) and `@tanstack/solid-table`.
- **Docs**: Add concise TSDoc (`/** ... */`) comments on exported components, hooks, and service functions.
