# Target Agent Guidelines: Android Presentation Shell (`ui/android`)

## Framework & Toolchain
- **Stack**: Kotlin, Jetpack Compose, Coroutines / StateFlow.
- **Package / Namespace**: Configured via `namespace` and `applicationId` in `ui/android/app/build.gradle.kts`.
- **Devices & Verification**: Use `AGENTS.md` for verification commands, `docs/CODING_STANDARDS.md` §4 for Android SDK, KDoc, Moshi/Retrofit `ApiError` mapping, and `BuildConfig.DEBUG` logging standards, and `docs/agents/hydrogen-deltas.md` for T3 Code emulator tools.

## Persistence & State (Planned)
- **Storage**: Android Jetpack Room with Kotlin Symbol Processing (KSP) *(not yet in `ui/android/app/build.gradle.kts`)*.
- **Offline Mirror**: `read_cache` entity storing endpoint URLs and raw JSON response text.
- **FIFO Outbox**: `mutation_outbox` Room entity with ascending integer primary key.
- **Concurrency**: Singleton background worker backed by Coroutine Mutex.
- **Credentials**: Sensitive JWT tokens stored in Android Keystore / EncryptedSharedPreferences.
