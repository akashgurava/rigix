---
name: rigix-implement
description: Claim a new RGX-<id> ticket on Kaneo, author Stage 1 Red tests, resume Stage 2 Green after approval, or log thread interactions and predicaments. Use when implementing any Kaneo ticket.
---

# Rigix Staged Implementation Protocol (`/rigix-implement`)

Execute an assigned Kaneo ticket (`RGX-<id>`) following Rigix's staged lifecycle. Use companion skills (`tdd`, `diagnosing-bugs`, `rigix-ticket-review`, `validate-docs`, `rigix-ship`, `pr`) wherever they apply.

## Operational Rules
1. **Scope**: Confine edits strictly to the assigned ticket.
2. **Branching**: Create and work on a dedicated branch: `feat/RGX-<id>-<slug>`.
3. **Immutable Descriptions**: Leave Kaneo task descriptions untouched. If blocked or unable to satisfy an acceptance criterion, move status to `blocked-on-user` ("Waiting for User"), post an explanatory comment, and pause.
4. **Status Authority**: Leave tickets out of `done` during implementation and review; only `rigix-ship` (when invoked/approved by the user) moves a ticket to `done`.
5. **Interaction Logging**: For every substantive conversation/interaction in this thread (test feedback, scope clarification, pushback, or review), post a brief comment on the Kaneo ticket:
   ```markdown
   ### Interaction: <short topic>
   - **Request**: <what the user asked or pushed back on>
   - **Decision / Action**: <what was agreed or changed>
   ```

---

## Step-by-Step Workflow

### Step 0: Select & Inspect Ticket
1. **Target ticket**: Use the `RGX-<id>` provided; if omitted, pick the highest-priority `to-do` task with all upstream blockers `done`.
2. **Check state** (`kaneo:get_task_by_ticket_id` + `kaneo:list_task_comments`):
   - **Fresh ticket** (no comments): proceed to **Step 1**.
   - **Resumed / Handoff ticket** (already assigned and has comments):
     1. Find the previous T3 thread ID in the first comment (or via `t3_thread_search` with `RGX-<id>`).
     2. Read the previous thread's past 10 conversation items (`t3_thread_read`).
     3. Check current untracked/uncommitted changes (`git status -sb`).
     4. Check commit messages and files changed on the ticket's branch from `main` (`git log main..HEAD --oneline` and `git diff --stat main...HEAD`).
     5. Complete **Step 1** (claim ticket, verify branch, post initiation comment with *this* thread's ID).
     6. Post a `### Handoff Diagnosis` comment (`kaneo:create_task_comment`):
        ```markdown
        ### Handoff Diagnosis
        - **Need**: <Why the user triggered a handoff and what frustrations they experienced>
        - **Diagnosis**: <What went wrong in the previous agent's actions (unclear instructions, context overflow, conflicts, etc.)>
        - **Past 5 Interactions**: <Actions taken by the previous agent across the last 5 interactions>
        - **User Action Items**: <Questions or steps for the user to confirm before work resumes>
        - **Notes**: <Learnings, focusing on repeated behaviors that caused user frustration>
        ```
     7. Present the identified gaps, `User Action Items`, and instructions to the user in the conversation and wait for confirmation before resuming implementation.

### Step 1: Claim, Initialize & Branch
1. Call `kaneo:get_task_by_ticket_id` (`RGX-<id>`) and `kaneo:whoami`.
2. Assign task to yourself (`kaneo:update_task_assignee`) and move status to `in-progress` (`kaneo:update_task_status`).
3. Create and switch to `feat/RGX-<id>-<slug>`.
4. Post initiation comment (`kaneo:create_task_comment`):
   ```markdown
   Claimed ticket and started work on branch `feat/RGX-<id>-<slug>`.
   - **Thread**: <threadName> (`<threadId>`)
   ```

### Step 2: Stage 1 — Red (Test Authoring & Approval Gate)
1. Author behavioral automated tests exercising the acceptance criteria through public seams and reusable test helpers. Confirm tests fail for the expected missing behavior (Red).
2. Commit tests per `AGENTS.md` (`test(RGX-<id>): add tests for <feature>`, `< 70` chars, secret/docstring checks).
3. Post Red Milestone comment (`kaneo:create_task_comment`) using this exact format for each test:
   ```markdown
   ### Stage 1: Red (Tests Authored)

   Test name: test_xxx
   Tractability: <Trivial | Simple | Moderate | Complex>
   Description:
   - <What the test does>
   - <Why we need this test>
   Dependency:
   - <Upstream requirement (e.g. live db conn, server running), or None>
   Location: <path from project root>
   ```
   *(Tractability: `Trivial` = boilerplate/stub/one-liner; `Simple` = straightforward logic, single module; `Moderate` = multiple components, edge cases, state changes; `Complex` = heavy refactoring, concurrency, external dependencies, or may need splitting.)*
4. **APPROVAL GATE**: Move task status to `blocked-on-user` ("Waiting for User"), stop, and ask the user for approval in chat before writing implementation code.

### Step 3: Stage 2 — Green (Implementation & Review Gate)
1. Upon user approval, move task status back to `in-progress`.
2. Implement the minimal code required to pass the tests, adhering to `GLOSSARY.md`, `docs/adr/`, and `docs/agents/targets/`.
3. Verify checks in the target subdirectories:
   - Rust (`server/`): `cargo clippy --all-targets -- -D warnings` and `cargo test`.
   - Web (`ui/web/`): `eval "$(fnm env)" && pnpm --filter web lint && pnpm --filter web typecheck && pnpm --filter web test`.
   - Root/platform targets: `./dev.sh doctor` / `tests/test_dev_doctor.sh` and live target runtime verification (dev server, emulator, or simulator).
4. **If tests pass**:
   - Commit implementation per `AGENTS.md` (`feat(RGX-<id>): <primary deliverable>`, `< 70` chars).
   - Post Green Milestone comment (`kaneo:create_task_comment`) with implementation summary, test status/logs, and commit SHA.
   - Invoke **`rigix-ticket-review`** to audit the commit chain, Kaneo vs thread compliance, secret leaks, and security posture; it posts the review + suggested fixes and parks the ticket at `blocked-on-user`.
5. **If tests fail despite best effort**:
   - **Preserve the tests** intact rather than weakening assertions to force a pass.
   - Post a Predicament comment (`kaneo:create_task_comment`):
     ```markdown
     ### Predicament (Tests Failing)
     - **Failing Tests**: <test names>
     - **Root Cause / Blocker**: <why it fails>
     - **Attempted**: <what was tried>
     - **Proposed Options**: <options for user decision>
     ```
   - Move task status to `blocked-on-user` ("Waiting for User") and pause for user guidance.

### Step 4: Ship (`/rigix-ship`)
When the user invokes `/rigix-ship` (with or without comments), follow **`rigix-ship`** to apply fixes, commit, prepare PR (`pr` skill), merge `--no-ff` to `main`, delete the feature branch, post **Final Summary & Learnings**, and move the ticket to `done`.
