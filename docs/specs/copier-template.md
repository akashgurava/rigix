# Copier Template Configuration & Conditional Directory Generation Specification

> **Status**: Approved (Not Yet Implemented) — `copier.yml` and CI Copier smoke-test jobs are planned.

## 1. Overview

This specification establishes the exact configuration for `copier.yml`, defining project identity variables, prompt questions, preset profiles, Jinja exclusion rules, and target-grouped documentation layout for Rigix template generation.

---

## 2. Target Matrix & Profiles

Rigix defines a server-authoritative core with decoupled presentation shells:

| Component | Target Path | Inclusion Status | Default in `default` | Default in `minimal` | Default in `full` |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **Backend Server** | `server/` | **Mandatory** | Yes | Yes | Yes |
| **Embedded Web Client** | `ui/web/` | **Mandatory** | Yes | Yes | Yes |
| **Android Presentation Shell** | `ui/android/` | Optional | **Yes** | No | Yes |
| **Apple Presentation Shell** | `ui/apple/` | Optional | No | No | Yes |

---

## 3. `copier.yml` Specification

```yaml
# ==============================================================================
# Rigix Copier Template Configuration
# ==============================================================================

_min_copier_version: "9.0.0"

# ------------------------------------------------------------------------------
# 1. Project Identity Prompts
# ------------------------------------------------------------------------------

project_name:
  type: str
  help: "Project repository slug (lowercase alphanumeric, hyphens, and underscores)"
  default: "rigix_app"
  validator: >-
    {% if not (project_name | regex_search('^[a-z0-9_-]+$')) %}
    project_name must only contain lowercase letters, numbers, hyphens, or underscores.
    {% endif %}

project_title:
  type: str
  help: "Human-readable application title"
  default: "{{ project_name | replace('-', ' ') | replace('_', ' ') | title }}"

project_description:
  type: str
  help: "Short project summary and tagline"
  default: "Self-hosted, offline-first application generated with Rigix"

app_id:
  type: str
  help: "Reverse-DNS application identifier (used by Android and Apple)"
  default: "com.example.{{ project_name | replace('_', '-') }}"
  validator: >-
    {% if not (app_id | regex_search('^[a-zA-Z0-9_]+(\\.[a-zA-Z0-9_-]+)+$')) %}
    app_id must follow reverse-DNS notation (e.g. com.example.my-app).
    {% endif %}

# Computed JVM-safe package name for Android Kotlin namespace & directories
package_name:
  type: str
  default: "{{ app_id | replace('-', '_') }}"

# ------------------------------------------------------------------------------
# 2. UI Presentation Shell Profile Selection
# ------------------------------------------------------------------------------

ui_profile:
  type: str
  help: "Select UI presentation shell profile"
  choices:
    - "default: Web + Android (Recommended)"
    - "minimal: Web only (Lightweight / Headless)"
    - "full: All active targets (Web, Android, Apple)"
    - "custom: Choose platforms individually"
  default: "default: Web + Android (Recommended)"

# Custom Platform Toggles (only prompted when ui_profile == 'custom')
include_android:
  type: bool
  help: "Include Android (Kotlin / Jetpack Compose / Room) shell?"
  default: true
  when: "{{ ui_profile.startswith('custom') }}"

include_apple:
  type: bool
  help: "Include Apple (Swift / SwiftUI / GRDB) shell?"
  default: false
  when: "{{ ui_profile.startswith('custom') }}"

# ------------------------------------------------------------------------------
# 3. Computed Target Flags
# ------------------------------------------------------------------------------

_include_android:
  type: bool
  default: >-
    {%- if ui_profile.startswith('default') -%}
      true
    {%- elif ui_profile.startswith('full') -%}
      true
    {%- elif ui_profile.startswith('minimal') -%}
      false
    {%- else -%}
      {{ include_android }}
    {%- endif -%}

_include_apple:
  type: bool
  default: >-
    {%- if ui_profile.startswith('full') -%}
      true
    {%- elif ui_profile.startswith('custom') -%}
      {{ include_apple }}
    {%- else -%}
      false
    {%- endif -%}

# ------------------------------------------------------------------------------
# 4. Conditional Directory and Documentation Exclusions
# ------------------------------------------------------------------------------

_exclude:
  - ".git"
  - ".DS_Store"
  - "copier.yml"
  # Android code and target docs
  - "{% if not _include_android %}ui/android/**{% endif %}"
  - "{% if not _include_android %}docs/agents/targets/android.md{% endif %}"
  # Apple code and target docs
  - "{% if not _include_apple %}ui/apple/**{% endif %}"
  - "{% if not _include_apple %}docs/agents/targets/apple.md{% endif %}"

# ------------------------------------------------------------------------------
# 5. Lifecycle Hooks
# ------------------------------------------------------------------------------

# Keep tasks empty for deterministic, offline, and instant template instantiation
_tasks: []
```

---

## 4. Target-Grouped Documentation Architecture

Target-specific instructions and agent operating protocols are organized under `docs/agents/targets/`:
- `web.md` — Mandatory (`Solid 2.0`, `Vite`, `Tailwind v4`, `idb`, Canvas ECharts)
- `android.md` — Conditional via `_include_android` (`Compose`, `Room`, `Flow`, Outbox)
- `apple.md` — Conditional via `_include_apple` (`SwiftUI`, `GRDB.swift`, `Actor` worker)

Root `AGENTS.md` routes to target guides under `docs/agents/targets/` (such as `web.md` and `android.md`), `GLOSSARY.md` defines cross-platform domain terms (`SSOT`, `Head-of-Line Blocking`, `Queue Quiescence`), and `docs/CODING_STANDARDS.md` defines cross-target strict-contract standards.

---

## 5. Template Verification Smoke-Test Matrix (Planned)

Planned CI tests will validate template generation across the three canonical profiles:

1. **Profile: `minimal`**:
   - Command: `copier copy --data 'project_name=smoke_minimal' --data 'ui_profile=minimal: Web only (Lightweight / Headless)' . /tmp/smoke_minimal`
   - Verification:
     - `server/` and `ui/web/` exist.
     - `docs/agents/targets/web.md` exists.
     - `ui/android` and `ui/apple` do not exist.
     - Platform docs for android and apple do not exist.

2. **Profile: `default`**:
   - Command: `copier copy --data 'project_name=smoke_default' --data 'ui_profile=default: Web + Android (Recommended)' . /tmp/smoke_default`
   - Verification:
     - `server/`, `ui/web/`, and `ui/android/` exist.
     - `docs/agents/targets/web.md` and `docs/agents/targets/android.md` exist.
     - `ui/apple` and `docs/agents/targets/apple.md` do not exist.

3. **Profile: `full`**:
   - Command: `copier copy --data 'project_name=smoke_full' --data 'ui_profile=full: All active targets (Web, Android, Apple)' . /tmp/smoke_full`
   - Verification:
     - `server/`, `ui/web/`, `ui/android/`, and `ui/apple/` exist.
     - `docs/agents/targets/web.md`, `docs/agents/targets/android.md`, and `docs/agents/targets/apple.md` exist.
