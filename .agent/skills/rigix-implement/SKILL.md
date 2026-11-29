---
name: rigix-implement
description: Implement a Kaneo ticket following Rigix's strict Staged Implementation Protocol (TDD, branch isolation, structured milestone/interaction comments, and human approval gates).
---

# Rigix Staged Implementation Protocol (`/rigix-implement`)

Execute an assigned Kaneo ticket (`RGX-<id>`) following Rigix's staged lifecycle. Prefer existing skills (`tdd`, `diagnosing-bugs`, `rigix-ticket-review`, `validate-docs`, `rigix-ship`, `pr`) wherever they apply.

## Strict Operational Rules
1. **Scope**: Confine work strictly to the assigned ticket.
2. **Branching**: Every ticket MUST have its own dedicated git branch: `feat/RGX-<id>-<slug>`.
3. **Task Description Immutability**: NEVER edit or modify task descriptions in Kaneo. If blocked or unable to satisfy a criterion, move status to `blocked-on-user` ("Waiting for User"), post a comment, and pause.
4. **Status Authority**: Never move a ticket to `done` during implementation or review; only `rigix-ship` (when invoked/approved by the user) transitions a ticket to `done`.
5. **Interaction Logging**: For every substantive conversation/interaction in this thread (test feedback, scope clarification, pushback, or review), post a brief comment on the Kaneo ticket:
   ```markdown
   ### Interaction: <short topic>
   - **Request**: <what the user asked or pushed back on>
   - **Decision / Action**: <what was agreed or changed>
   ```

---

## Step-by-Step Workflow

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
1. Author behavioral automated tests against public interfaces/seams exercising the acceptance criteria (design reusable helpers/modules; skip existence-only fluff). Confirm they fail for the right reasons (Red).
2. Commit tests per `AGENTS.md` commit rules (`test(RGX-<id>): add tests for <feature>`, `< 70` chars, no secrets).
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
4. **APPROVAL GATE**: Move task status to `blocked-on-user` ("Waiting for User"), stop, and ask the user for approval in chat before implementing.

### Step 3: Stage 2 — Green (Implementation & Review Gate)
1. Upon user approval, move task status back to `in-progress`.
2. Implement the minimal code required to pass the tests, adhering to `GLOSSARY.md`, `docs/adr/`, and `docs/agents/targets/`.
3. Run typechecking, linters (`cargo clippy --all-targets -- -D warnings` / `tsc`), tests, and live target runs (e.g. emulator/simulator for UI targets).
4. **If tests pass**:
   - Commit implementation per `AGENTS.md` commit rules (`feat(RGX-<id>): <primary deliverable>`, `< 70` chars, no secrets).
   - Post Green Milestone comment (`kaneo:create_task_comment`) with implementation summary, test status/logs, and commit SHA.
   - Invoke **`rigix-ticket-review`** to audit the commit chain, Kaneo vs thread compliance, secret leaks, and security posture; it posts the review + suggested fixes and moves the ticket to `blocked-on-user` ("Waiting for User").
5. **If tests fail despite best effort**:
   - **Keep the tests intact** — never weaken or rewrite tests to force a pass.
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
When the user invokes `rigix-ship` (with or without comments), follow **`rigix-ship`** to apply fixes, commit, prepare PR (`pr` skill), merge to `main`, delete the feature branch, post **Final Summary & Learnings**, and move the ticket to `done`.
