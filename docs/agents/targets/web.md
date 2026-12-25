# Target Agent Guidelines: Web Client (`ui/web`)

## Framework & Toolchain
- **Runtime**: Node.js `v26.13.1` (LTS) via `fnm` + `pnpm`. In non-interactive agent shells, run `eval "$(fnm env)"` before `node`/`pnpm` commands so the `fnm` Node 26 toolchain is active.
- **Stack**: Solid 2.0 (`solid-js`, `@solidjs/web`), TypeScript (Strict), Vite (Oxc compiler), Tailwind CSS v4 (`@tailwindcss/vite`), Vitest (see `ui/web/package.json` for exact versions).
- **Dev Server & Commands**: Vite serves on port `8978` with `/api` proxied to `http://localhost:8977` (`ui/web/vite.config.ts`); follow `docs/agents/hydrogen-deltas.md` for `IsDaemon: true` and `t3_preview_list` constraints. See `AGENTS.md` for verification commands (`ui/web/dist` output; `format`/`check` auto-fix with Biome).
- **Status**: **Mandatory Core Target** (`ui/web/` scaffolded; Kubb OpenAPI types/Zod generation and Axum `rust-embed` static embedding are implemented; `idb`, Apache ECharts, and TanStack Table are planned target contracts).

## Target Architecture Contracts
- **Contract**: Derive DTO interfaces and strict Zod response schemas from `docs/specs/openapi.json` via Kubb (`pnpm --filter web api:gen`) with OpenAPI drift checks per `docs/adr/0002-solid-web-csr.md` and `docs/CODING_STANDARDS.md` §1.
- **Persistence & State**: IndexedDB via `idb` implementing `read_cache`, `mutation_outbox`, and `navigator.locks.request('rigix_outbox_drain', ...)` per `docs/specs/client-storage.md` and `docs/specs/outbox-sync.md`.
- **UI Primitives & Visualizations**: Native HTML5 `<dialog>`, `popover="auto"`, and `<details>` without third-party component libraries; declarative typed JSX wrappers over Apache ECharts (Canvas/WebGL) and `@tanstack/solid-table`.
- **Docs & Standards**: Follow `docs/agents/ts-standards.md`.
