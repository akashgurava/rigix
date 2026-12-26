# Target Agent Guidelines: Apple Presentation Shell (`ui/apple`)

## Framework & Toolchain
- **Stack**: Swift 6, SwiftUI, Swift Concurrency (async/await, Actors).
- **Current Baseline**: macOS-only SwiftPM package using CommandLineTools (`RigixCoreTests` via Swift Testing):
  - Launch & Config: `./dev.sh doctor apple` checks `xcode-select` and `swift`; `./dev.sh apple` launches the Axum server, bundles `Rigix.app`, and launches it directly (`RIGIX_SERVER_URL` in `AppConfiguration` overrides `http://localhost:8977`, requiring HTTPS for non-loopback hosts); `ui/apple/Sources/RigixCore/openapi.json` symlinks `docs/specs/openapi.json` for Swift OpenAPI Generator.
  - Build: `swift build --package-path ui/apple -Xswiftc -warnings-as-errors`
  - Test: `swift test --package-path ui/apple -Xswiftc -warnings-as-errors -Xswiftc -load-plugin-library -Xswiftc /Library/Developer/CommandLineTools/usr/lib/swift/host/plugins/testing/libTestingMacros.dylib` (`RIGIX_LIVE_SERVER_URL` enables live-server tests; `--skip UnreachableServerTests` skips `UnreachableServerTests`)
  - Lint / Format: `cd ui/apple && swiftlint --strict` (using `ui/apple/.swiftlint.yml`, also in `.githooks/pre-commit`) and `cd ui/apple && swiftformat --lint .` (`swiftformat .` to format, using `ui/apple/.swiftformat`)
- **Planned**: iOS Simulator / Xcode development (`device_list`, `device_open`, `device_screenshot`).

## Persistence & State (Planned)
- **Local Storage & Outbox**: GRDB.swift (`read_cache` mirror, `mutation_outbox` FIFO queue drained by a Swift Actor worker) and Secure Enclave / iOS & macOS Keychain for credentials per [0003-client-local-storage-and-outbox.md](../../adr/0003-client-local-storage-and-outbox.md), [0004-offline-outbox-and-cache-sync-contract.md](../../adr/0004-offline-outbox-and-cache-sync-contract.md), [client-storage.md](../../specs/client-storage.md), and [outbox-sync.md](../../specs/outbox-sync.md).
