# 0005: Copier Template Questions and Conditional Target Directory Generation

## Status
Approved (Not Yet Implemented)

## Context

Rigix is a domain-agnostic project template providing a compiled Rust backend server (`server/`) and decoupled client presentation shells under `ui/` (`web`, `android`, `apple`).

When bootstrapping a new project via Copier, developers have diverse platform requirements. Forcing all active frontend skeletons onto every downstream project imposes substantial maintenance overhead, repository bloat, and heavy local SDK prerequisites (Android Studio/SDK, Xcode/macOS).

However, unstructured or excessive prompt questions create cognitive fatigue. Furthermore:
1. `server/` and `ui/web/` form the operational core of self-hosted homelab applications: the compiled Rust binary directly embeds the static CSR web bundle (`ui/web/dist`) to deliver an immediate, zero-ops web interface at `/`. Making either optional introduces unnecessary branching in the backend server and Docker build definitions.
2. Mobile targets require dedicated platform SDKs. Kotlin/Compose on Android (`ui/android`) is the preferred default mobile shell, while Apple (`ui/apple`) is optional.
3. Downstream agent guidelines and documentation must remain strictly scoped to the active platforms without polluting unselected repositories with irrelevant architecture docs.

## Decision

1. **Mandatory Core Targets**:
   - `server/` and `ui/web/` are non-optional and always generated. No exclusion prompts are presented for them.
   - The Axum server statically embeds `ui/web/dist`, and the multi-stage `Dockerfile` always builds both `ui/web` and `server/`.

2. **Template Profile Presets (`ui_profile`)**:
   - `copier.yml` exposes a single `ui_profile` choice (`default`, `minimal`, `full`, `custom`) that derives `_include_android` and `_include_apple` without prompting per-target flags in preset modes (exact choice strings and Jinja expressions live in `docs/specs/copier-template.md` §3).

3. **Core Identity & Sanitized Namespace Variables**:
   - `copier.yml` prompts for `project_name`, `project_title`, `project_description`, and `app_id`, and derives a JVM-safe `package_name` for Android Gradle and Kotlin namespaces (exact validators and transforms live in `docs/specs/copier-template.md` §3).

4. **Conditional Directory Exclusion via `_exclude`**:
   - Exclusion is managed strictly through Jinja expressions in `copier.yml`'s `_exclude` list covering both code trees (`ui/<target>/**`) and target docs (`docs/agents/targets/<target>.md`), keeping source repository directory names unmangled for full IDE and LSP compatibility.

5. **Target-Grouped Documentation Architecture**:
   - General guidelines reside in root `AGENTS.md` and `GLOSSARY.md`.
   - Platform-specific instructions are modularized under `docs/agents/targets/<target>.md` and conditionally excluded when their target is disabled.

6. **Zero-Task Lifecycle**:
   - Project generation performs static file copying and Jinja rendering only, leaving `_tasks: []` empty for fast, offline, deterministic instantiation.

7. **Three-Profile CI Test Matrix**:
   - Automated template test harness verifies the three canonical profiles: `minimal`, `default`, and `full`.

## Consequences

- Fast and intuitive project bootstrapping: most users select `default` or `minimal` in a single prompt.
- Clean downstream repositories with zero dead code or orphaned documentation for inactive platforms.
- Complete separation between template authoring and runtime generation without mangled folder names.
- Zero network dependencies during template copy.
