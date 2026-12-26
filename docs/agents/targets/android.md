# Target Agent Guidelines: Android Presentation Shell (`ui/android`)

## Framework & Toolchain
- **Stack**: Kotlin, Jetpack Compose Foundation (SDK levels in `ui/android/app/build.gradle.kts`, without Material UI unless explicitly specified), Coroutines / StateFlow.
- **Tooling**: Keep Gradle wrapper, AGP, Kotlin, and Maven dependencies (`ui/android/gradle/libs.versions.toml`) at verified latest stable `<release>` versions.
- **Config & Diagnostics**: Run `./dev.sh doctor android` to verify JDK 17+, `ANDROID_HOME`, and `adb`; override `BuildConfig.RIGIX_BASE_URL` via Gradle property `RIGIX_BASE_URL` (default `http://192.168.1.2:8978` in `ui/android/app/build.gradle.kts`), with debug cleartext opt-in in `ui/android/app/src/debug/AndroidManifest.xml`.
- **KDoc**: Document `companion object`s (public class, interface, and function KDoc presence is tool-enforced via `detekt` per `docs/CODING_STANDARDS.md` §6).
- **Contracts**: Enforce recursive Moshi unknown-field rejection (`StrictFailOnUnknownFactory`), mapping `ErrorBody` to `ApiError.HttpError`, timeouts to `ApiError.TimeoutError`, network errors to `ApiError.NetworkError`, and `JsonDataException`, `JsonEncodingException`, or empty response bodies to `ApiError.ParseError` (surfaced via `HealthState` / `HealthMonitor`).
- **Logging**: Gate `HttpLoggingInterceptor` and failure logs on `BuildConfig.DEBUG`.
- **Devices & Verification**: Use [AGENTS.md](../../../AGENTS.md) for verification commands and [hydrogen-deltas.md](../hydrogen-deltas.md) (Hydrogen) or [helium-deltas.md](../helium-deltas.md) (Helium) for T3 Code emulator tools.

## Persistence & State (Planned)
- **Local Storage & Outbox**: Android Jetpack Room + KSP (`read_cache` URL/raw-JSON mirror, `mutation_outbox` ascending-PK FIFO queue drained by a Coroutine Mutex worker), and Android Keystore / EncryptedSharedPreferences for JWTs per [0003-client-local-storage-and-outbox.md](../../adr/0003-client-local-storage-and-outbox.md), [0004-offline-outbox-and-cache-sync-contract.md](../../adr/0004-offline-outbox-and-cache-sync-contract.md), [client-storage.md](../../specs/client-storage.md), and [outbox-sync.md](../../specs/outbox-sync.md) *(not yet in `ui/android/app/build.gradle.kts`)*.
