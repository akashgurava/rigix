# Agent Operating Guidelines

## Universal Boundaries
- **Clarify First**: When a requirement, target, or file path is missing or has multiple valid interpretations, ask one concise question and wait.
- **Edit Gate**: When the user asks for a plan, review, or conversation (or says no edits), only read/discuss until the user replies with approval to edit.
- **Generated Code**: Regenerate OpenAPI clients/models via the target's codegen script/task; keep generated files unedited.
- **Destructive Git**: Leave `git push`, `git reset --hard`, `git rebase`, and `git clean -fd` to the user.

## Verification Commands
- **Diagnostics**: `./dev.sh doctor`
- **Rust (`server/`)**: `cd server && cargo test && cargo clippy --all-targets -- -D warnings`
- **Web (`ui/web/`)**: `eval "$(fnm env)"` (non-interactive shells), then `pnpm --filter web lint`, `pnpm --filter web test`, `pnpm --filter web typecheck`, `pnpm --filter web build`
- **Android (`ui/android/`)**: `./dev.sh doctor android && cd ui/android && ./gradlew test generateOpenApiModels assembleDebug`

## Index
- **Agent Docs**: Read `docs/agents/hydrogen-deltas.md` before creating, editing, or reviewing `AGENTS.md`, skills, or agent docs (including via `writing-for-agents`).
- **Conversation Mode**: Read `docs/agents/conversation-mode.md` when `"Conversation mode ON"` is active.
- **Tickets & Triage**: Read `docs/agents/issue-tracker.md` and `docs/agents/triage-labels.md` when working on or triaging a Kaneo ticket (`RGX-<id>`).
- **Target Guides**: Read `docs/agents/targets/` and `docs/agents/ts-standards.md` before editing `server/`, `ui/web/`, or `ui/android/`.
- **Architecture & Domain**: Read `GLOSSARY.md`, `docs/CODING_STANDARDS.md`, `docs/adr/`, and `docs/specs/` when designing or changing domain boundaries.
