# Target Agent Guidelines: Apple Presentation Shell (`ui/apple`)

## Framework & Toolchain
- **Stack**: Swift 6, SwiftUI, Swift Concurrency (async/await, Actors).
- **Bundle ID**: Configured via `PRODUCT_BUNDLE_IDENTIFIER` in the Xcode target build settings (planned with full Xcode/iOS setup).
- **Current Baseline**: macOS-only SwiftPM package (`swift build --package-path ui/apple -Xswiftc -warnings-as-errors` and `swift run --package-path ui/apple -Xswiftc -warnings-as-errors RigixCoreChecks`) using CommandLineTools.
- **Planned**: `swift test` (lowest disk-footprint setup, `RGX-42`) and iOS Simulator / Xcode development (`RGX-43`; `device_list`, `device_open`, `device_screenshot`).

## Persistence & State
- **Storage**: GRDB.swift (raw SQLite wrapper with zero ORM overhead).
- **Offline Mirror**: `read_cache` table with endpoint text PK and raw payload string.
- **FIFO Outbox**: `mutation_outbox` table drained by a Swift Actor concurrency worker.
- **Credentials**: Secure Enclave / iOS & macOS Keychain.
