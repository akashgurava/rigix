# Target Agent Guidelines: Apple Presentation Shell (`ui/apple`)

## Framework & Toolchain
- **Stack**: Swift 6, SwiftUI, Swift Concurrency (async/await, Actors).
- **Bundle ID**: Configured via `PRODUCT_BUNDLE_IDENTIFIER` in the Xcode target build settings.
- **Devices**: For iOS Simulator testing in T3 Code, use `device_list`, `device_open` (returning the pinned `agent-device` CLI), and `device_screenshot`.

## Persistence & State
- **Storage**: GRDB.swift (raw SQLite wrapper with zero ORM overhead).
- **Offline Mirror**: `read_cache` table with endpoint text PK and raw payload string.
- **FIFO Outbox**: `mutation_outbox` table drained by a Swift Actor concurrency worker.
- **Credentials**: Secure Enclave / iOS & macOS Keychain.
