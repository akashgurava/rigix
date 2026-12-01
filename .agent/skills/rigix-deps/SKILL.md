---
name: rigix-deps
description: Check latest stable dependency versions across Rust, Web, Docker, and Android using live registries instead of guessing from memory.
---

# Rigix Dependency Version Checker

Never guess dependency or toolchain versions from memory. Query the authoritative registry for each target.

## 1. Rust (`server/`)
- Run `cargo outdated --root-deps-only` (if installed) or `cargo update --dry-run` inside `server/`.
- For specific crates, query crates.io: `curl -s https://crates.io/api/v1/crates/<crate> | jq '.crate.max_stable_version'`.

## 2. Web (`ui/web/`)
- Run `eval "$(fnm env)" && pnpm --filter web outdated`.
- For specific packages: `pnpm view <pkg> version`.

## 3. Android (`ui/android/`)
- **Gradle**: `curl -s https://services.gradle.org/versions/current | jq -r '.version'`.
- **Google Maven** (AGP, AndroidX, Compose): `curl -s https://dl.google.com/dl/android/maven2/<group_path>/maven-metadata.xml | grep '<release>'`.
- **Maven Central** (Kotlin, OkHttp, Retrofit, Moshi, Coroutines): `curl -s https://repo1.maven.org/maven2/<group_path>/<artifact>/maven-metadata.xml | grep '<release>'`.

## 4. Docker (`Dockerfile`)
- Check `node`, `rust`, and `alpine` official image tags via Docker Hub API or `docker pull` / `skopeo` before pinning.

## Output
Present a concise table: `Target | Package | Current | Latest Stable | Notes`.
