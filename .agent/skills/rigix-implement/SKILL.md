---
name: rigix-implement
description: Claim a new RGX-<id> ticket on Kaneo, author Stage 1 Red tests, resume Stage 2 Green after approval, or log thread interactions and predicaments. Use when implementing any Kaneo ticket.
---

# Rigix Staged Implementation Protocol (`/rigix-implement`)

Execute an assigned Kaneo ticket (`RGX-<id>`) on a dedicated `feat/RGX-<id>-<slug>` branch. Use companion skills (`tdd`, `diagnosing-bugs`, `rigix-deps`, `validate-docs`, `pr`) when their trigger applies.

## Operational Rules
1. **Scope**: Confine edits to the assigned ticket. Treat Kaneo task descriptions as read-only; record all scope, test, and blocker updates via `kaneo:create_task_comment`.
2. **Status Authority**: Keep tickets in `in-progress` or `blocked-on-user` during implementation; do not transition a ticket to `done` in this workflow.
3. **Interaction Logging**: Post a `### Interaction: <topic>` comment (`Request` and `Decision / Action`) on the Kaneo ticket whenever a user message changes scope, acceptance criteria, tests, architecture, or dependencies.

---

## Workflow

### Step 0: Select & Inspect Ticket
1. **Target**: Use the provided `RGX-<id>`, or pick the highest-priority `to-do` task with all upstream blockers `done`.
2. **Inspect** (`kaneo:get_task_by_ticket_id` + `kaneo:list_task_comments`):
   - **Fresh ticket** (no comments): proceed to **Step 1**.
   - **Resumed / Handoff ticket** (has comments): read the last 10 items of the previous T3 thread (`t3_thread_read` with `limit: 10, maxCharsPerItem: 4000`), check `git status -sb` and `git log main..HEAD --oneline`, complete **Step 1**, post a `### Handoff Diagnosis` comment (`Need`, `Diagnosis`, `Past 5 Interactions`, `User Action Items`, `Notes`), and confirm `User Action Items` with the user before resuming.

### Step 1: Claim, Initialize & Branch
1. Call `kaneo:get_task_by_ticket_id` (`RGX-<id>`) and `kaneo:whoami`.
2. Assign task to yourself (`kaneo:update_task_assignee`), move status to `in-progress` (`kaneo:update_task_status`), and switch to `feat/RGX-<id>-<slug>`.
3. Post initiation comment (`kaneo:create_task_comment`) with the **T3 thread ID**:
   ```markdown
   Claimed ticket and started work on branch `feat/RGX-<id>-<slug>`.
   - **Thread**: <threadName> (`<threadId>`)
   ```

### Step 2: Stage 1 — Red (Tests & Approval Gate)
1. Author behavioral tests exercising acceptance criteria through public seams and reusable helpers, confirming they fail for the expected missing behavior.
2. Keep intermediate edits in the working tree; commit once at the Red boundary (`test(RGX-<id>): add tests for <feature>`).
3. Execute `kaneo:create_task_comment` (Red Milestone listing each test's **Test name**, **Tractability** (`Trivial` | `Simple` | `Moderate` | `Complex`), **Description**, **Dependency**, and **Location**) and `kaneo:update_task_status` (`blocked-on-user`) **before** writing any chat output.
4. **APPROVAL GATE**: Pause and request user approval before implementing.

### Step 3: Stage 2 — Green (Implementation)
1. Upon approval, move status to `in-progress`. Run `rigix-deps` before adding or upgrading any dependency.
2. Implement the minimal code to pass tests, adhering to bounded `GLOSSARY.md` slices, relevant ADRs in `docs/adr/`, and the edited target's guide in `docs/agents/targets/`.
3. Run the target's verification commands from `AGENTS.md` (unit/integration tests, linter, typecheck, and live runtime check).
4. **If tests pass**: commit once at the Green boundary (`feat(RGX-<id>): <deliverable>`) and post the Green Milestone comment (summary, checks, commit SHA) **before** writing chat output.
5. **If tests fail**: keep failing tests intact, post a `### Predicament (Tests Failing)` comment (`Failing Tests`, `Root Cause`, `Attempted`, `Proposed Options`) and move status to `blocked-on-user` **before** writing chat output, then pause.

---

## Response Style
- **Token-starter**: Begin directly with `Stage 1 Red — RGX-<id>`, `Stage 2 Green — RGX-<id>`, or `Blocked — RGX-<id>`.
- **Layout / Cap**: Present a single Markdown table (`Test | Tractability | Location | Notes` at Red; `Check | Result | Notes` at Green/Predicament) plus the commit SHA line; omit step-by-step narration.

## Hard Gates
- Complete all `git commit`, `kaneo:create_task_comment`, and `kaneo:update_task_status` calls **before** emitting any user-facing summary at gates.
- Obtain explicit user approval after Stage 1 Red before editing implementation code in Stage 2.
- Keep failing tests intact and park the ticket at `blocked-on-user` whenever Stage 2 tests fail.
