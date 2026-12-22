# Target Agent Guidelines: Android Presentation Shell (`ui/android`)

## Framework & Toolchain
- **Stack**: Kotlin, Jetpack Compose, Coroutines / StateFlow.
- **Package / Namespace**: Configured via `namespace` and `applicationId` in `ui/android/app/build.gradle.kts`.
- **Devices & Verification**: Use `AGENTS.md` for verification commands and `docs/CODING_STANDARDS.md` §4 for Android SDK, KDoc, Moshi/Retrofit `ApiError` mapping, and `BuildConfig.DEBUG` logging standards; for emulator testing in T3 Code, use `device_list`, `device_open` (returning the pinned `agent-device` CLI), and `device_screenshot`.

## Persistence & State (Planned)
- **Storage**: Android Jetpack Room with Kotlin Symbol Processing (KSP) *(planned; not yet in `ui/android/app/build.gradle.kts`)*.
- **Offline Mirror**: `read_cache` entity storing endpoint URLs and raw JSON response text *(planned)*.
- **FIFO Outbox**: `mutation_outbox` Room entity with ascending integer primary key *(planned)*.
- **Concurrency**: Singleton background worker backed by Coroutine Mutex *(planned)*.
- **Credentials**: Sensitive JWT tokens stored in Android Keystore / EncryptedSharedPreferences *(planned)*.
