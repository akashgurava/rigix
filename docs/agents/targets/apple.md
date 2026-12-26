# Target Agent Guidelines: Apple Presentation Shell (`ui/apple`)

## Framework & Toolchain
- **Stack**: Swift 6, SwiftUI, Swift Concurrency (async/await, Actors).
- **Current Baseline**: macOS-only SwiftPM package using CommandLineTools (`RigixCoreTests` via Swift Testing):
  - Launch & Config: `./dev.sh doctor apple` checks `xcode-select` and `swift`; `./dev.sh apple` launches the Axum server, bundles `Rigix.app`, and opens it (`RIGIX_SERVER_URL` in `AppConfiguration` overrides `http://localhost:8977`, requiring HTTPS for non-loopback hosts); `ui/apple/Sources/RigixCore/openapi.json` symlinks `docs/specs/openapi.json` for Swift OpenAPI Generator.
  - Build: `swift build --package-path ui/apple -Xswiftc -warnings-as-errors`
  - Test: `swift test --package-path ui/apple -Xswiftc -warnings-as-errors -Xswiftc -load-plugin-library -Xswiftc /Library/Developer/CommandLineTools/usr/lib/swift/host/plugins/testing/libTestingMacros.dylib` (`RIGIX_LIVE_SERVER_URL` enables live-server tests; `--skip UnreachableServerTests` skips `UnreachableServerTests`)
  - Lint / Format: `cd ui/apple && swiftlint --strict` (using `ui/apple/.swiftlint.yml`, also in `.githooks/pre-commit`) and `cd ui/apple && swiftformat --lint .` (`swiftformat .` to format, using `ui/apple/.swiftformat`)
- **Planned**: iOS Simulator / Xcode development (`device_list`, `device_open`, `device_screenshot`).

## Persistence & State (Planned)
- **Storage**: GRDB.swift (raw SQLite wrapper with zero ORM overhead).
- **Offline Mirror**: `read_cache` table with endpoint text PK and raw payload string.
- **FIFO Outbox**: `mutation_outbox` table drained by a Swift Actor concurrency worker.
- **Credentials**: Secure Enclave / iOS & macOS Keychain.
