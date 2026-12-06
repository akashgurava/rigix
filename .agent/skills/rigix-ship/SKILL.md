---
name: rigix-ship
description: Use when shipping an audited Rigix ticket or when the user invokes /rigix-ship (with or without review-override comments).
---

# Rigix Ship Protocol (`/rigix-ship`)

Finalize and ship an audited `feat/RGX-<id>-<slug>` branch after `rigix-ticket-review`.

## Step 1: Read Review & User Instructions
1. Fetch the Kaneo ticket (`kaneo:get_task_by_ticket_id`) and latest `### Ticket & Branch Review` comment (`kaneo:list_task_comments`).
2. Read any user comments or overrides passed alongside `/rigix-ship`:
   - **No user comments**: apply all suggested fixes/actions listed in `rigix-ticket-review`.
   - **With user comments**: follow the user's instructions (skipping, modifying, or adding to the suggested fixes accordingly).
3. If fixes are needed, move Kaneo ticket status to `in-progress` while applying them; if zero fixes are needed, proceed directly to Step 3.

## Step 2: Apply Fixes, Verify & Commit
1. Apply the required code, test, doc, or Kaneo-comment fixes (e.g., adding any missing `Interaction` comments).
2. Run typechecking, linters, and tests in the relevant subdirectories (`server/`: `cargo clippy --all-targets -- -D warnings && cargo test`; `ui/web/`: `eval "$(fnm env)" && pnpm --filter web lint && pnpm --filter web typecheck && pnpm --filter web test && pnpm --filter web build`) plus live target verification if applicable.
3. Verify zero secrets/credentials (`.env`, keys, tokens) in diff or untracked files.
4. Commit new changes cleanly per `AGENTS.md` (`<type>(RGX-<id>): <primary deliverable>`, `< 70` chars, atomic stage commit).

## Step 3: PR Brief, Merge & Branch Cleanup
1. Invoke the **`pr`** skill to generate the structured PR summary and include it in the final output/PR if opening a remote PR (note: T3 Code's built-in PR tool prompts on Git push hooks below `Full access`, and `watch_pull_request` is parent-only).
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
