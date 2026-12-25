# Target Agent Guidelines: Web Client (`ui/web`)

## Framework & Toolchain
- **Runtime**: Node.js 26 LTS via `fnm` + `pnpm` (see [AGENTS.md](../../../AGENTS.md) for non-interactive `fnm` shell setup and `ui/web/package.json` for exact versions).
- **Stack**: Solid 2.0 (`solid-js`, `@solidjs/web`), TypeScript (Strict), Vite (Oxc compiler), Tailwind CSS v4 (`@tailwindcss/vite`), Vitest (see `ui/web/package.json` for exact versions).
- **Dev Server & Commands**: Vite serves on port `8978` with `/api` proxied to `http://localhost:8977` (`ui/web/vite.config.ts`); follow [hydrogen-deltas.md](../hydrogen-deltas.md) for `IsDaemon: true` and `t3_preview_list` constraints. See [AGENTS.md](../../../AGENTS.md) for verification commands (`ui/web/dist` output) and `ui/web/package.json` for `format`/`check` Biome auto-fix scripts.
- **Status**: **Mandatory Core Target** (`ui/web/` scaffolded; Kubb OpenAPI types/Zod generation and Axum `rust-embed` static embedding are implemented; `idb`, Apache ECharts, and TanStack Table are planned target contracts).

## Target Architecture Contracts
- **Contract**: Derive DTO interfaces and strict Zod response schemas from `docs/specs/openapi.json` via Kubb (`pnpm --filter web api:gen`) with OpenAPI drift checks per [0002-solid-web-csr.md](../../adr/0002-solid-web-csr.md) and [CODING_STANDARDS.md](../../CODING_STANDARDS.md) §1.
- **Persistence & State**: IndexedDB via `idb` implementing `read_cache`, `mutation_outbox`, and `navigator.locks.request('rigix_outbox_drain', ...)` per [client-storage.md](../../specs/client-storage.md) and [outbox-sync.md](../../specs/outbox-sync.md).
- **UI Primitives & Visualizations**: Native HTML5 `<dialog>`, `popover="auto"`, and `<details>` without third-party component libraries; declarative typed JSX wrappers over Apache ECharts (Canvas/WebGL) and `@tanstack/solid-table`.
- **Docs & Standards**: Follow [ts-standards.md](../ts-standards.md).
