# Target Agent Guidelines: Desktop Shell (`ui/tauri`)

> **Status: On Hold** — Implementation of `ui/tauri/` is deferred until Tauri v3 exits RC and reaches a stable GA release. `tauri` has been temporarily removed from active `x-client-platform` values in `server/` and `docs/specs/openapi.json`.

## Framework & Toolchain
- **Stack**: Tauri (Rust desktop shell wrapping `ui/web/dist`).
- **Platforms**: Desktop targets (macOS, Linux, Windows), with optional mobile targets if configured once Tauri v3 GA lands.
- **Role**: Desktop shell packaging `ui/web/dist` natively without duplicating frontend logic.

## Packaging & Asset Delivery
- **Frontend Dist**: Points to local web build `ui/web/dist` (via `../../web/dist` in `tauri.conf.json` once scaffolded).
- **Offline Boot**: Native webview loads local embedded static HTML/JS/CSS across all platforms without requiring an active network connection.
- **Backend Connection**: Runtime-configurable API base URL with local IndexedDB storage.

## Target Build & Run Verification (Planned / On Hold)
Once `ui/tauri` exits On Hold status, agents working on it must verify both compilation and live runtime execution:
1. **Desktop (macOS)**: `cargo tauri dev` (run long-lived dev servers with `IsDaemon: true` per [hydrogen-deltas.md](../hydrogen-deltas.md) / [helium-deltas.md](../helium-deltas.md)) or `cargo tauri build` running locally.
2. **Mobile (Android / iOS)**: `cargo tauri android dev` on an active emulator (use T3 Code `device_list`, `device_open` with `agent-device` CLI, and `device_screenshot`; `cargo tauri ios dev` / iOS Simulator is planned).
3. **Linux**: Containerized build verification via Docker.
4. **Windows**: Cross-compilation typecheck (`cargo check --target x86_64-pc-windows-msvc`) with final MSI packaging verified in CI.
