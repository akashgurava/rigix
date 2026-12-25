# Target Agent Guidelines: Android Presentation Shell (`ui/android`)

## Framework & Toolchain
- **Stack**: Kotlin, Jetpack Compose Foundation (SDK levels in `ui/android/app/build.gradle.kts`, without Material UI unless explicitly specified), Coroutines / StateFlow.
- **Tooling**: Keep Gradle wrapper, AGP, Kotlin, and Maven dependencies (`ui/android/gradle/libs.versions.toml`) at verified latest stable `<release>` versions.
- **KDoc**: Document `companion object`s (public class, interface, and function KDoc presence is tool-enforced via `detekt` per `docs/CODING_STANDARDS.md` §6).
- **Contracts**: Enforce recursive Moshi unknown-field rejection (`StrictFailOnUnknownFactory`), mapping `ErrorBody` to `ApiError.HttpError`, timeouts to `ApiError.TimeoutError`, network errors to `ApiError.NetworkError`, and `JsonDataException`, `JsonEncodingException`, or empty response bodies to `ApiError.ParseError` (surfaced via `HealthState` / `HealthMonitor`).
- **Logging**: Gate `HttpLoggingInterceptor` and failure logs on `BuildConfig.DEBUG`.
- **Devices & Verification**: Use `AGENTS.md` for verification commands and `docs/agents/hydrogen-deltas.md` for T3 Code emulator tools.

## Persistence & State (Planned)
- **Storage**: Android Jetpack Room with Kotlin Symbol Processing (KSP) *(not yet in `ui/android/app/build.gradle.kts`)*.
- **Offline Mirror**: `read_cache` entity storing endpoint URLs and raw JSON response text.
- **FIFO Outbox**: `mutation_outbox` Room entity with ascending integer primary key.
- **Concurrency**: Singleton background worker backed by Coroutine Mutex.
- **Credentials**: Sensitive JWT tokens stored in Android Keystore / EncryptedSharedPreferences.
