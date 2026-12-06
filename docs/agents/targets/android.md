# Target Agent Guidelines: Android Presentation Shell (`ui/android`)

## Framework & Toolchain
- **Stack**: Kotlin, Jetpack Compose, Coroutines / StateFlow.
- **Package / Namespace**: Configured via `namespace` and `applicationId` in `ui/android/app/build.gradle.kts`.
- **Verification & Devices**: Run `./dev.sh doctor android && cd ui/android && ./gradlew test generateOpenApiModels assembleDebug`; for emulator testing in T3 Code, use `device_list`, `device_open` (returning the pinned `agent-device` CLI), and `device_screenshot`.

## Persistence & State
- **Storage**: Android Jetpack Room with Kotlin Symbol Processing (KSP).
- **Offline Mirror**: `read_cache` entity storing endpoint URLs and raw JSON response text.
- **FIFO Outbox**: `mutation_outbox` Room entity with ascending integer primary key.
- **Concurrency**: Singleton background worker backed by Coroutine Mutex.
- **Credentials**: Sensitive JWT tokens stored in Android Keystore / EncryptedSharedPreferences.
