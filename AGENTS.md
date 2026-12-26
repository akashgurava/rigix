# Agent Operating Guidelines

## Universal Boundaries
- **Clarify First**: Ask 1–2 crisp questions and wait before acting whenever any of these are missing or unspecified: target file/module, scope/retention boundaries on broad verbs (`clean up`, `refactor`, `migrate`, `remove`), choice among 2+ valid libraries/patterns, or API/DB/UI/error contracts.
- **Edit Gate**: When the user asks for a plan, review, or conversation (or says no edits), only read/discuss until the user replies with approval to edit.
- **Generated Code**: Regenerate OpenAPI clients/models via the target's codegen script/task; keep generated files unedited.
- **Destructive Git**: Leave `git reset --hard`, `git rebase`, and `git clean -fd` to the user.
- **Ticket Lifecycle & Close Gate**: Follow `Discovery -> Red -> Green (sliced) -> Review (Code / Validate Docs) -> Ticket Review`; `"close"` closes only the active stage and posts its closing comment. Refuse `done`—even on `"close the ticket"`—until ACs (`- [ ]`) are checked and `/rigix-ticket-review` completes, stating both blockers.
- **Ticket Lifecycle & Close Gate**: Follow `Discovery -> Red -> Green (sliced) -> Review (Code / Validate Docs) -> Ticket Review`; `"close"` closes only the active stage and posts its closing comment. Refuse `done`—even on `"close the ticket"`—until ACs (`- [ ]`) are checked and `/rigix-ticket-review` completes, stating both blockers.

## Response Style
- **Start & End**: Begin directly with the outcome, answer, or first heading. End immediately after the final fact, table, or verification line—omit greetings, filler, and trailing action prompts.
- **Audience**: Calibrate depth by domain:
  - **DB / Data / Pipelines**: Expert — peer-to-peer, skip basics.
  - **Server / Backend**: Advanced — concise, assume strong systems mental model.
  - **UI (Web / Android / Apple / a11y / i18n / contrast)**: Novice — briefly define UI concepts and trade-offs.
- **Visuals**: Lead directly with a Markdown table (with a `Notes` column; no prose before or after) for ≥2-item comparisons, metrics, and module/screen/function breakdowns, or a Mermaid `flowchart` for flows, state transitions, and core function logic. Include only what was asked; omit unrequested plumbing (e.g., serialization, logging).
- **Ordering**: Sort recommendations/libraries by popularity/adoption (descending), findings/risks by severity (descending), and procedures chronologically.
- **Facts First**: State `Unknown` or `Not verified` for anything not directly observed in files or tool output; never guess or extrapolate.
- **Ticket Links**: Format every `RGX-<n>` mention in chat as `[RGX-<n>](<kaneo_base_url>/dashboard/workspace/<workspaceId>/project/<projectId>/board?taskId=<taskId>)` (link text `RGX-<n>` only); resolve `<kaneo_base_url>` and uncached IDs per `docs/agents/issue-tracker.md`.

## Verification Commands
- **Diagnostics & Dev CLI**: `./dev.sh doctor` (also `./dev.sh doctor android`, `./dev.sh doctor apple`); runtime targets: `./dev.sh dev`, `./dev.sh apple`, `./dev.sh serve`, `./dev.sh docker` (`./dev.sh help` for flags)
- **Repo Scripts & Docs**: `for t in tests/test_*.sh; do bash "$t"; done`, `sh scripts/test-commit-msg.sh`, and `uv run --script scripts/check-docs.py` (`--self-test` for fixtures)
- **Rust (`server/`)**: `cd server && cargo test && cargo clippy --all-targets -- -D warnings`
- **Web (`ui/web/`)**: `eval "$(fnm env)"` (non-interactive shells), then `pnpm --filter web lint`, `pnpm --filter web test`, `pnpm --filter web typecheck`, `pnpm --filter web build`
- **Android (`ui/android/`)**: `export JAVA_HOME="${JAVA_HOME:-/opt/homebrew/opt/openjdk@21/libexec/openjdk.jdk/Contents/Home}" ANDROID_HOME="${ANDROID_HOME:-/opt/homebrew/share/android-commandlinetools}" && export PATH="$JAVA_HOME/bin:$PATH"` (non-interactive shells), then `cd ui/android && ./gradlew --no-daemon ktlintCheck detekt lintDebug test generateOpenApiModels assembleDebug`
- **Apple (`ui/apple/`)**: See `docs/agents/targets/apple.md` (`swift build` / `swift test` commands).

## Index
- **Runtime & Skill Deltas**: Read `docs/agents/hydrogen-deltas.md` or `docs/agents/helium-deltas.md` before coding, researching, executing global skills, orchestrating subagents/hooks, or editing `AGENTS.md`, skills, or agent docs.
- **Code Review Deltas**: Read `docs/agents/code-review-deltas.md` before running `/code-review`.
- **Conversation Mode**: Read `docs/agents/conversation-mode.md` when `"Conversation mode ON"` is active.
- **Tickets & Triage**: Read `docs/agents/issue-tracker.md` for any Kaneo read, search, retro, or ticket (`RGX-<id>`) task; read `docs/agents/triage-labels.md` when triaging or applying labels.
- **Target Guides**: Read the matching file in `docs/agents/targets/` (`web.md` + `docs/agents/ts-standards.md` for `ui/web/`, `android.md` for `ui/android/`, `apple.md` for `ui/apple/`) before editing that target.
- **Architecture & Domain**: Follow `docs/agents/domain.md` (search first and read bounded `StartLine`/`EndLine` slices of `GLOSSARY.md`, `docs/CODING_STANDARDS.md`, and relevant `docs/adr/` or `docs/specs/` files) when designing or changing domain boundaries.
