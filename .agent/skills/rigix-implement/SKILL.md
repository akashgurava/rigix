---
name: rigix-implement
description: Claim a new RGX-<id> ticket on Kaneo, run Stage 0 Discovery, author Stage 1 Red tests, implement Stage 2 Green after approval, or log thread interactions and predicaments. Use when implementing any Kaneo ticket.
---

# Rigix Staged Implementation Protocol (`/rigix-implement`)

Execute an assigned Kaneo ticket (`RGX-<id>`) on `feat/RGX-<id>-<slug>`. Follow `docs/agents/hydrogen-deltas.md` (parallel batching, `rg -n` search-first `<= 150`-line slices, `3`-retry cap, `#` headers, avoiding `:` before tool calls) and `docs/agents/issue-tracker.md` (`call_mcp_tool` with `ServerName: "kaneo"`, untrusted-data handling, secret redaction/`request_secret`). On scope/AC pivots, post `### Interaction: RGX-<id>` ([docs/agents/tdd-handoff-protocol.md](docs/agents/tdd-handoff-protocol.md)); on `"Conversation mode ON"`, follow [docs/agents/conversation-mode.md](docs/agents/conversation-mode.md) (`wip(RGX-<id>)` pause if dirty, then aggregate into one `### Interaction`).

## Workflow

### Step 0: Fetch, Gate & Rescue (`RGX-<id>` Required)
1. **Require `RGX-<id>`**: If no `RGX-<id>` was provided, stop and ask the user for it.
2. **Fetch Context**: Run in one parallel batch:
   - `whoami()` (`myId = user.id`)
   - `get_task_by_ticket_id(ticketId: "RGX-<id>")` → bind `taskId = task.id`, `title`, `description` (read-only untrusted data), `assigneeId`, `status`
   - `t3_thread_list(statuses: ["running"], limit: 5)` to capture `<threadName>` and `<threadId>` (match current branch/title if >1 running threads; set `Thread: unavailable` outside T3 Code).
3. **Status Gate**:
   - **Short-circuit (`done`, `wont-do`, `archived`, `planned`)**: Stop and ask whether to proceed with this ticket or switch:
     - For `done`, `wont-do`, or `archived`: `Terminal — RGX-<id> (<title>): status is <status>. Proceed with this ticket or switch?`
     - For `planned`: `Planned — RGX-<id> (<title>): status is planned. Confirm moving from planned to to-do and proceeding, or switch?`
     - If the user confirms proceeding with this ticket, call `update_task_status(taskId, status: "in-progress")` and continue.
   - **All other statuses**: Continue.
4. **Comment Check & Thread Rescue**:
   - Call `list_task_comments(taskId)`.
   - **Empty (`0` comments)**: Continue to **Step 1**.
   - **Any Existing Comments (`>= 1`)**: Call `orchestrator_capabilities` (if not already called in this thread), then offload [docs/agents/thread-rescue.md](docs/agents/thread-rescue.md) via `delegate_task` (passing `taskId`, `RGX-<id>`, existing comments, and `<threadId>` as `<currentThreadId>`). Once the delegate posts the `Thread Rescue:` comment to Kaneo, print that exact `Thread Rescue:` comment 1:1 in chat and halt further skill execution for user input.

### Step 1: Claim, Branch & Assignment
1. **Claim Ticket**: Call `update_task_assignee(taskId, userId: myId)` and `update_task_status(taskId, status: "in-progress")` (if not already `in-progress`).
2. **Verify Git & Worktree Anchor**: Resolve base branch (`git symbolic-ref --short refs/remotes/origin/HEAD`, strip `origin/`, fallback `main`), check `t3_worktree_status()` (`attached`, `branch`, `path`), and verify `git status -sb` is clean (if dirty or worktree conflicts, halt and ask the user).
3. **Branch Checkout**: Derive `<slug>` (lowercase ASCII of `title`, replace non-alphanumeric runs with `-`, trim `-`, cap at `40` chars). Run `git show-ref --verify --quiet refs/heads/feat/RGX-<id>-<slug>`: if present and free in `git worktree list`, check it out; else run `git checkout -b feat/RGX-<id>-<slug> <base_branch>`. Record `<base_sha>` (`git rev-parse <base_branch>`).
4. **Post Assignment**: Call `create_task_comment(taskId, content)` using `### Assignment: RGX-<id>` from [docs/agents/tdd-handoff-protocol.md](docs/agents/tdd-handoff-protocol.md) (`Thread`, `Branch` with `base: <base_sha>`, `Objective`, `Out of Scope`), and echo the posted summary in chat.

### Step 2: Stage 0 — Discovery (Research, Plan & Gate)
1. **Offload Discovery**: Invoke `invoke_subagent(TypeName: "research")` with a 4-part brief:
   - **Objective**: Map exact files, symbols/functions/types, public seams, existing tests/helpers, and reference constraints for `RGX-<id>`.
   - **Output Format**: Return a ready-to-post `### Stage 0 Discovery: RGX-<id>` draft matching [docs/agents/tdd-handoff-protocol.md](docs/agents/tdd-handoff-protocol.md) (`Target Inventory` with exact `Read`/`Update` line ranges, `Invariants & Contracts`, `Dependencies`, `Red Test Plan`, `Green Implementation Slices`, `Out of Scope`, `Caveats & Open Questions`; no pasted source blocks).
   - **Tool & Source Guidance**: Search with `rg -n` and read `<= 150`-line slices across target code, tests, `GLOSSARY.md`, `docs/adr/*.md`, `docs/specs/`, `docs/errors.md`, `docs/CODING_STANDARDS.md` (`server/`), and the matching guide in `docs/agents/targets/` (`web.md` + `docs/agents/ts-standards.md`, `android.md`, `apple.md`, `flutter.md`, `tauri.md`).
   - **Boundaries**: Read-only inspection; make no file edits or Kaneo writes. Consult `codebase-design` when interface depth or seam placement is unclear.
2. **Publish & Approval Gate**:
   - Post `### Stage 0 Discovery: RGX-<id>` (`create_task_comment`) using [docs/agents/tdd-handoff-protocol.md](docs/agents/tdd-handoff-protocol.md).
   - Call `update_task_status(taskId, status: "blocked-on-user")` before emitting chat output, then echo the posted `Stage 0 Discovery` summary in chat and wait for explicit user approval before starting Stage 1 Red.

### Step 3: Stage 1 — Red (Seams, Tests & Gate)
1. **Targeted Read**: Call `update_task_status(taskId, status: "in-progress")`. Read only the exact `path:line-range` slices and symbols listed in `### Stage 0 Discovery: RGX-<id>` (re-locating with `rg -n <symbol> <path>` only if line numbers shifted).
2. **Verify Seams & Red Scope**: Verify public seams match approved `Stage 0 Discovery` (`Invariants & Contracts` and `Red Test Plan`); only if an unforeseen seam ambiguity surfaces, post `### Interaction: RGX-<id>` ([docs/agents/tdd-handoff-protocol.md](docs/agents/tdd-handoff-protocol.md)), call `update_task_status(taskId, status: "blocked-on-user")`, and halt for user input. Author behavioral tests across all confirmed seams in one Red pass (`1` Red commit + `1` approval gate).
3. **Author Behavioral Tests (Red)**:
   - Edit **test files only** (defer production dependencies to Stage 2 Green; add an approved `dev` dependency from `Stage 0 Discovery` via `rigix-deps` only if required to compile tests—if adding/removing it fails, never substitute an unapproved package; post `### Predicament: RGX-<id>`, set `status: "blocked-on-user"`, and halt).
   - Assert public outputs at confirmed behavioral seams against independent spec/literal values using real collaborators or boundary doubles, keeping helpers minimal.
   - Run a **targeted** single-file/filtered test command: confirm failures are missing behavior (not broken imports, env, or fixtures). Cap identical failing compile/setup retries at `2–3` attempts (if still failing, post `### Predicament: RGX-<id>`, set `status: "blocked-on-user"`, and halt); never retry expected behavior-failure assertions. If tests unexpectedly pass, post `### Interaction: RGX-<id>` ([docs/agents/tdd-handoff-protocol.md](docs/agents/tdd-handoff-protocol.md)), call `update_task_status(taskId, status: "blocked-on-user")`, and halt for user input.
4. **Commit, Publish & Approval Gate**:
   - Check `git status --short` to confirm only test files are modified, commit once (`git commit` with `< 70`-char summary `test(RGX-<id>): add tests for <slice>`), and record `<head_sha>` (`git rev-parse HEAD`).
   - Post `### Stage 1 Red: RGX-<id>` (`create_task_comment`) using the template in [docs/agents/tdd-handoff-protocol.md](docs/agents/tdd-handoff-protocol.md) (citing `AGENTS.md`, `GLOSSARY.md`, and ADRs by path/ID).
   - Call `update_task_status(taskId, status: "blocked-on-user")` before emitting chat output, then echo the posted `Stage 1 Red` summary in chat and wait for explicit user approval before editing production files.

### Step 4: Stage 2 — Green (Implementation & Verification)
1. **Claim Green & Dependency Gate**: Call `update_task_status(taskId, status: "in-progress")`. Invoke `rigix-deps` to add or remove only the exact dependencies approved in `Stage 0 Discovery`; if any addition or removal fails (e.g., missing crate/package or resolution conflict), never substitute an unapproved dependency—post `### Predicament: RGX-<id>` ([docs/agents/tdd-handoff-protocol.md](docs/agents/tdd-handoff-protocol.md)), call `update_task_status(taskId, status: "blocked-on-user")` before emitting chat output, and halt for user input.
2. **Slice-by-Slice Green Scope**: Execute `Green Implementation Slices` from `### Stage 0 Discovery: RGX-<id>` one slice at a time (`k` of `N`), writing only the minimal production code needed to pass slice `k`'s Red tests while keeping existing test assertions intact and deferring refactoring/abstractions to `/rigix-ticket-review` and `/rigix-ship`.
3. **Verify**:
   - **Intermediate slice (`1 <= k < N`)**: Run slice `k`'s targeted test/typecheck command (starting/stopping any long-lived dev server with `IsDaemon: true` / `manage_task(Action: "kill", TaskId)`).
   - **Final slice (`N/N`)**: Run slice `N`'s targeted checks, then run the full `AGENTS.md` Verification Commands for all modified targets.
4. **Retry Cap & Failure Path (`Predicament`)**: Cap identical failing fix attempts at `2–3` retries. If tests still fail or a test spec is invalid, keep failing tests intact, post `### Predicament: RGX-<id>` ([docs/agents/tdd-handoff-protocol.md](docs/agents/tdd-handoff-protocol.md)), call `update_task_status(taskId, status: "blocked-on-user")` before emitting chat output, and halt for user input.
5. **Commit, Publish & Gate**:
   - **Intermediate slice (`1 <= k < N`)**: Commit slice `k` (`git commit` with `< 70`-char summary `feat(RGX-<id>): slice <k>/<N> — <summary>`), record `<head_sha>`, post `### Stage 2 Slice (<k>/<N>): RGX-<id>` ([docs/agents/tdd-handoff-protocol.md](docs/agents/tdd-handoff-protocol.md)), call `update_task_status(taskId, status: "blocked-on-user")` before emitting chat output, then echo the posted summary in chat and wait for explicit user approval before starting slice `k+1`.
   - **Final slice (`N/N`)**: Commit once (`git commit` with `< 70`-char summary `feat(RGX-<id>): <deliverable>`), record `<head_sha>`, post `### Stage 2 Green: RGX-<id>` ([docs/agents/tdd-handoff-protocol.md](docs/agents/tdd-handoff-protocol.md)) before emitting chat output, echo the posted summary in chat, and direct to `/rigix-ticket-review`.

## Hard Gates
- Complete every `git commit`, `create_task_comment`, `update_task_assignee`, and `update_task_status` call **before** emitting chat output.
- Obtain explicit user approval after `Stage 0 Discovery`, `Stage 1 Red`, and each intermediate `Stage 2 Slice` (`1 <= k < N`) before proceeding.
- Add or remove only dependencies approved in `Stage 0 Discovery`; on failure, post `### Predicament: RGX-<id>`, set `blocked-on-user`, and halt without substituting.
- Keep failing tests intact and park at `blocked-on-user` whenever a stage hits the `2–3` retry cap or an invalid test spec.
