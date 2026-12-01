# Agent Operating Guidelines

## Agent Skills
Use repository skills in `.agent/skills/` (and global skills `tdd`, `pr`, `diagnosing-bugs`, `code-review`) when their domain applies:
- `rigix-ticket-format` — when creating, grooming, or splitting Kaneo tickets (`RGX-<id>`).
- `rigix-implement` — when claiming or implementing a Kaneo ticket (`RGX-<id>`).
- `rigix-ticket-review` — when auditing a feature branch, Kaneo comments vs T3 thread, secrets, and security.
- `rigix-ship` — when the user invokes `/rigix-ship` or approves merging an audited branch.
- `rigix-deps` — when checking or upgrading dependency versions across Rust, Web, Docker, and Android.
- `validate-docs` — when auditing Markdown docs and ADRs against the codebase.

### Reference Docs
- **Coding standards**: When reviewing or writing code across targets — see `docs/CODING_STANDARDS.md`.
- **Issue tracker**: When claiming, querying, or updating Kaneo tasks — see `docs/agents/issue-tracker.md`.
- **Triage labels**: When mapping triage roles to Kaneo status/tags — see `docs/agents/triage-labels.md`.
- **Domain docs**: When exploring the repo or naming domain concepts — see `docs/agents/domain.md` and `GLOSSARY.md`.
- **Presentation shells**: When editing any `ui/<target>` directory — see `docs/agents/targets/`.
- **TypeScript standards**: When writing or reviewing TypeScript in `ui/web/` — see `docs/agents/ts-standards.md`.
- **Conversation mode**: When the user says `"Conversation mode ON"` — read `docs/agents/conversation-mode.md` and follow it until `"Conversation mode OFF"`.

## Repository Layout & Verification Commands
- **Diagnostics**: Run `./dev.sh doctor` at repo root to verify local toolchain prerequisites.
- **Rust server (`server/`)**: No root `Cargo.toml` exists; run `cargo test` and `cargo clippy --all-targets -- -D warnings` inside `server/`.
- **Web client (`ui/web/`)**: Run `eval "$(fnm env)"` in non-interactive shells, then `pnpm --filter web lint`, `pnpm --filter web test`, `pnpm --filter web typecheck`, and `pnpm --filter web build` (use `pnpm --filter web format` or `check` for Biome auto-fixes; no root `package.json`).
- **Android client (`ui/android/`)**: Run `./dev.sh doctor android`, then `cd ui/android && ./gradlew test generateOpenApiModels assembleDebug`.
- **Target Execution Policy**: For UI or platform targets, verify both build/unit tests and live runtime execution (`ui/web`: `http://localhost:8978` renders `"Server Healthy"`; `ui/android`: `adb install` + launch shows `"System Healthy"`; if no device/emulator is attached, park at `blocked-on-user`).

## Task & Source Control Rules
- **Base & Authority**: Base implementations on active specifications (`docs/adr/`, `docs/specs/`), the current codebase, and the Kaneo ticket's acceptance criteria.
- **Immutable Ticket Descriptions**: Keep Kaneo task descriptions untouched (acceptance checkboxes are reserved for human review). If blocked or a description issue prevents progress, post an explanatory comment, move status to `blocked-on-user` ("Waiting for User"), and pause.
- **Git Policy**:
  - Ticket branches use `feat/RGX-<id>-<slug>` (`git checkout -b feat/RGX-<id>-<slug>`).
  - Keep intermediate edits in the working tree; commit atomically (`git add <files> && git commit -m "<type>(RGX-<id>): <primary deliverable>"`, summary `< 70` chars) only at logical stage boundaries (`Red`, `Green`, `Ship` fixes) or when explicitly asked.
  - Before staging/committing, verify zero `.env`/secrets/keys, module (`//!`) and item (`///`/TSDoc) docstrings on new code, zero `unwrap()`/`expect()` in production paths, and passing stage checks.
  - Reserve `git merge --no-ff` + `git branch -d` exclusively for `/rigix-ship` upon user approval; keep `git push`, `git reset --hard`, `git rebase`, and `git clean -fd` strictly off-limits autonomously.
- **Status Gate**: Keep tickets out of `done` during `rigix-implement` and `rigix-ticket-review`; transition to `done` exclusively via `/rigix-ship` when invoked/approved by the user.

## Engineering Standards
- **TDD**: Build behavior in tight `red-green-refactor` slices against public interfaces.
- **Deep Modules**: Expose narrow public/crate-internal interfaces (`pub(crate)` by default) hiding implementation complexity.
- **Generated Code**: Never hand-edit or manually duplicate generated code (e.g., OpenAPI clients/models). Always regenerate via the target's codegen script/task.
- **Domain Language**: Follow `GLOSSARY.md` terms and `docs/adr/` decisions; flag conflicts explicitly rather than overriding silently.
