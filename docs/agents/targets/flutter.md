# Target Agent Guidelines: Flutter Presentation Shell (`ui/flutter`)

## Framework & Toolchain
- **Stack**: Dart, Flutter (Multi-platform mobile & desktop).
- **Devices**: For Android Emulator testing in T3 Code, use `device_list`, `device_open` (returning the pinned `agent-device` CLI), and `device_screenshot` (iOS Simulator support is planned).

## Persistence & State
- **Storage**: Drift (type-safe reactive persistence for SQLite).
- **Offline Mirror**: `read_cache` table with raw string envelopes.
- **FIFO Outbox**: `mutation_outbox` table with sequential FIFO processing.
- **Credentials**: `flutter_secure_storage` backed by platform-native keychains.
