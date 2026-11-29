---
name: rigix-ship
description: Apply review fixes (incorporating any user comments), commit cleanly, prepare PR via the pr skill, merge feat branch into main, delete the feature branch, and move the Kaneo ticket to done. Use when shipping an audited ticket or when the user invokes /rigix-ship.
---

# Rigix Ship Protocol (`/rigix-ship`)

Finalize and ship an audited `feat/RGX-<id>-<slug>` branch after `rigix-ticket-review`.

## Step 1: Read Review & User Instructions
1. Fetch the Kaneo ticket (`kaneo:get_task_by_ticket_id`) and latest `### Ticket & Branch Review` comment (`kaneo:list_task_comments`).
2. Read any user comments or overrides passed alongside `rigix-ship`:
   - **No user comments**: apply all suggested fixes/actions listed in `rigix-ticket-review`.
   - **With user comments**: follow the user's instructions (skipping, modifying, or adding to the suggested fixes accordingly).
3. Move Kaneo ticket status to `in-progress` while applying fixes (if any fixes are needed).

## Step 2: Apply Fixes, Verify & Commit
1. Apply the required code, test, doc, or Kaneo-comment fixes (e.g., adding any missing `Interaction` comments).
2. Run typechecking, linters (`cargo clippy --all-targets -- -D warnings`, `tsc`), full test suite, and live target run if applicable. Confirm 100% pass rate and zero warnings.
3. Verify zero secrets/credentials (`.env`, keys, tokens) in diff or untracked files.
4. Commit any new changes cleanly per `AGENTS.md` (`< 70` chars, primary deliverable, no micro-commits).

## Step 3: PR Brief, Merge & Branch Cleanup
1. Invoke the **`pr`** skill to generate the structured PR summary (`Summary` visual/tree, `Evidence` before/after, `Merge Danger` door + blast radius) and include it in the final output/PR if opening a remote PR.
2. Merge the feature branch into `main` using `--no-ff` (preserves branch start/close boundaries and branch name after deletion) and delete the local feature branch:
   ```bash
   git checkout main && git merge --no-ff feat/RGX-<id>-<slug> -m "merge(RGX-<id>): <primary deliverable>" -m "Branch: feat/RGX-<id>-<slug>"
   git branch -d feat/RGX-<id>-<slug>
   ```
   *(Push to `origin` only if explicitly requested by the user.)*

## Step 4: Final Summary, Learnings & Mark `done`
1. Post the closing comment via `kaneo:create_task_comment`:
   ```markdown
   ### Final Summary & Learnings
   - **Merged**: `feat/RGX-<id>-<slug>` → `main` (`<short-sha>`)
   - **Delivered**: <1-3 bullets of completed deliverables + fixes applied>
   - **Verification**: <test/linter/live-run pass summary>

   #### Learnings
   - <1-3 bullets capturing pushbacks, review findings, or gotchas from this thread>
   ```
2. Move the Kaneo ticket status to `done` via `kaneo:update_task_status`.
3. Hand back to the user with the `pr` summary, merge SHA, and confirmation that the ticket is `done`.
