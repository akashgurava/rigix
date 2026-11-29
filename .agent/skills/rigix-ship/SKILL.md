---
name: rigix-ship
description: Prepare PR summary via the pr skill, merge an approved Rigix feature branch into main, clean up the branch, and post final summary and learnings to Kaneo. Use when the user approves merging a completed ticket.
---

# Rigix Ship & Merge Protocol (`/rigix-ship`)

Ship an approved `feat/RGX-<id>-<slug>` branch cleanly to `main` and close out the agent's Kaneo record.

## Pre-Flight Gate
1. Confirm the working tree is clean (`git status`) and all stage checks pass (tests + linter/typechecker). If uncommitted work remains, run `rigix-commit` first.
2. Confirm a `rigix-ticket-review` comment with verdict `PASS` exists for the current branch head; if absent or stale, run `rigix-ticket-review` first.

## Step 1: Generate PR / Merge Brief (`pr` skill)
Invoke the **`pr`** skill to produce the structured PR body (`Summary` visual/tree, `Evidence` before/after test output, `Merge Danger` door + blast radius).
- If the user has **not** yet explicitly approved merging to `main`, present this PR brief, move the Kaneo ticket to `blocked-on-user`, and wait for explicit approval.

## Step 2: Merge & Clean Up (Upon Explicit Approval)
1. Switch to `main` and merge the feature branch (prefer `--ff-only` when linear, or clean merge):
   ```bash
   git checkout main && git merge feat/RGX-<id>-<slug>
   ```
2. Delete the local feature branch:
   ```bash
   git branch -d feat/RGX-<id>-<slug>
   ```
3. Push to `origin` **only** if the user explicitly asked to push.

## Step 3: Post Final Summary & Learnings to Kaneo
Post a concise closing comment via `kaneo:create_task_comment`:

```markdown
### Final Summary & Learnings
- **Merged**: `feat/RGX-<id>-<slug>` → `main` (`<short-sha>`)
- **Delivered**: <1-3 bullets of completed deliverables>
- **Verification**: <test/linter/live-run pass summary>

#### Learnings
- <1-3 bullets capturing pushbacks, review findings, or gotchas encountered in this thread>
```

## Step 4: Finalize Ticket State
- Move the Kaneo ticket status to `in-review` via `kaneo:update_task_status` (or confirm it is in `in-review`).
- **CRITICAL**: Never move a ticket to `done`; inform the user the branch is merged and ready for them to mark `done`.
