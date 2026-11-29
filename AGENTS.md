# Agent Operating Guidelines

## Agent skills

Reach for the repository's skills in `.agent/skills/` (and global skills like `tdd`, `pr`, `diagnosing-bugs`, `code-review`) before inventing ad-hoc workflows:

| Skill | When to use |
| :--- | :--- |
| `rigix-ticket-format` | Creating, grooming, or splitting Kaneo tickets (`RGX-<id>`). |
| `rigix-implement` | Claiming and executing a Kaneo ticket end-to-end (Red → Approval → Green → Review). |
| `rigix-ticket-review` | Auditing commit chain, Kaneo comments vs thread, secret leaks, and security; posts fixes and parks at `blocked-on-user`. |
| `rigix-ship` | Applying review fixes (plus any user comments), committing, `pr` brief, merging to `main`, deleting feature branch, and marking `done`. |
| `validate-docs` | Auditing ADRs and Markdown docs against the codebase. |

### Reference Docs
- **Issue tracker**: Kaneo MCP protocol (`whoami`, frontier query, status gates) — see `docs/agents/issue-tracker.md`.
- **Triage labels**: 5-role triage vocabulary mapped to Kaneo statuses/tags — see `docs/agents/triage-labels.md`.
- **Domain docs**: Single-context repository layout (`GLOSSARY.md` and `docs/adr/`) — see `docs/agents/domain.md`.
- **Presentation Shell Targets**: Target-specific architecture, persistence, and state guidelines — see `docs/agents/targets/`.

## Codebase Scope
- **Greenfield**: Base all implementations strictly on the active specification and the current working directory tree.
- **Task Authority**: Feature requirements, acceptance criteria, and task history reside in the Kaneo issue tracker.
- **Task Description Immutability**: Agents are STRICTLY FORBIDDEN from modifying or editing task descriptions in Kaneo at any time. Acceptance criteria checkboxes are reserved for human review. If an agent discovers an issue with the description, encounters missing prerequisites (e.g. SDK/toolchain installation), or is unable to satisfy an acceptance criterion, it MUST NOT edit the task; it must move the task status to `blocked-on-user` ("Waiting for User"), post a detailed explanatory comment on the task, and pause.

## Source Control Boundary
- **Git Command Policy**:
  - Allowed autonomously:
    - `git grep` (code search).
    - `git checkout -b feat/RGX-<id>-<slug>` (creating and switching to ticket branch per /implement protocol).
    - `git status` and `git diff` (inspecting working tree state).
  - Allowed on explicit user instruction or `/rigix-implement` / `/rigix-ship` milestones: `git add`, `git commit`, and (during `rigix-ship` only) `git merge --no-ff` + `git branch -d`.
  - Strictly off-limits autonomously: `git push`, `git reset --hard`, `git rebase`, `git clean -fd`.

## Working Tree & Commits (When Authorized)
- **Working Tree**: Keep intermediate edits in the working tree; commit only at logical stage boundaries (`Red`, `Green`, `Ship` fixes) or on explicit user ask (no micro-commits).
- **Pre-Commit Gate**: Verify zero leaked secrets/credentials (`.env`, API keys, tokens, private keys), docstrings (`//!`, `///`, TSDoc) on new code, zero `unwrap()`/`expect()` in production paths, and stage-appropriate test/linter status.
- **Atomic Commits**: Stage and commit target files in one step:
  `git add <files> && git commit -m "<type>(RGX-<id>): <primary deliverable>"` (summary strictly `< 70` chars naming the main deliverable).

## Engineering Standards
- **TDD**: Build behavior in tight, test-driven slices (`red-green-refactor`).
- **Deep Modules**: Expose simple interfaces that hide rich, robust implementation details.
- **Domain Language**: Settle domain vocabulary in `GLOSSARY.md` and hard architectural choices in `docs/adr/`.


## Staged Implementation Protocol
Follow **`rigix-implement`** for ticket execution (claim + thread ID comment → Stage 1 Red → `blocked-on-user` → Stage 2 Green → `rigix-ticket-review` → `blocked-on-user` → `rigix-ship`).

- **Target Execution Policy**: For any UI or platform target, verification requires both a successful test build and a live test run on the target's runtime/emulator (e.g. Android app on Android emulator, Apple app on iOS simulator).
- **Status Gate**: Never move a task to `done` during `rigix-implement` or `rigix-ticket-review`; only `rigix-ship` (when invoked/approved by the user) transitions a ticket to `done`.

## Completion Criteria
Before declaring a task ready for `rigix-ship` (at `blocked-on-user`):
1. All newly introduced behavior has corresponding automated tests.
2. The project's type checker and test suite pass with zero errors.
3. Target build and live runtime execution on emulator/simulator succeed.
4. The git working tree is completely clean with all deliverables committed.
5. `rigix-ticket-review` has audited the commit chain, Kaneo vs thread, secret leaks, and security posture, and parked the ticket at `blocked-on-user`.
