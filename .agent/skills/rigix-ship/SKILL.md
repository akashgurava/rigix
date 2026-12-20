---
name: rigix-ship
description: Use when shipping an audited Rigix ticket or when the user invokes /rigix-ship (with or without review-override comments).
---

# Rigix Ship Protocol (`/rigix-ship`)

Finalize and ship an audited `feat/RGX-<id>-<slug>` branch after `rigix-ticket-review`. Follow [docs/agents/hydrogen-deltas.md](../../../docs/agents/hydrogen-deltas.md) (`rg -n` search-first, `StartLine`/`EndLine` slices `<= 800` lines / `45 KiB`, `3`-retry cap, `#` headers, untrusted-data handling, secret redaction) and [docs/agents/issue-tracker.md](../../../docs/agents/issue-tracker.md) (`call_mcp_tool` with `ServerName: "kaneo"`).

## Step 1: Read Review & User Instructions
1. Fetch the Kaneo ticket (`get_task_by_ticket_id`) and latest `### Ticket & Branch Review` comment (`list_task_comments`).
2. Read any user comments or overrides passed alongside `/rigix-ship`:
   - **No user comments**: apply all suggested fixes/actions listed in `rigix-ticket-review`.
   - **With user comments**: follow the user's instructions (skipping, modifying, or adding to the suggested fixes accordingly).
3. If fixes are needed, move Kaneo ticket status to `in-progress` (`update_task_status`) while applying them; if zero fixes are needed, proceed directly to Step 3.

## Step 2: Apply Fixes, Verify & Commit
1. Apply the required code, test, doc, or Kaneo-comment fixes (e.g., adding any missing `Interaction` comments).
2. Run [AGENTS.md](../../../AGENTS.md) `## Verification Commands` for every modified target, plus the matching strictness script (`scripts/find-loose-rust.sh`, `scripts/find-loose-ts.sh`, or `scripts/find-loose-kotlin.sh`) individually when production code changed.
3. Verify zero secrets/credentials (`.env`, keys, tokens) in diff or untracked files.
4. Commit new changes cleanly (`<type>(RGX-<id>): <primary deliverable>`, `< 70` chars, atomic stage commit).

## Step 3: PR Brief, Merge & Branch Cleanup
1. Resolve `<base_branch>` (`git symbolic-ref --short refs/remotes/origin/HEAD`, strip `origin/`, fallback `main`).
2. **Remote push / PR gate**: Push to `origin` or open a remote PR only if explicitly requested by the user (below `Full access`, T3 Code's PR tool prompts on Git push hooks; `watch_pull_request` is parent-only). Invoke the **`pr`** skill to generate the structured PR summary.
3. Merge the feature branch into `<base_branch>` using `--no-ff` (preserves branch start/close boundaries and branch name after deletion), delete the local feature branch, and push `<base_branch>` to `origin` (in linked Git worktrees where `<base_branch>` is already checked out in the primary worktree, run the merge from the primary worktree):
   ```bash
   git checkout <base_branch> && git merge --no-ff feat/RGX-<id>-<slug> -m "merge(RGX-<id>): <primary deliverable>" -m "Branch: feat/RGX-<id>-<slug>"
   git branch -d feat/RGX-<id>-<slug>
   git push origin <base_branch>
   ```

## Step 4: Final Summary, Learnings & Mark `done`
Complete all `git commit`, `create_task_comment`, and `update_task_status` calls **before** emitting final chat output:
1. Post `### Final Summary & Learnings: RGX-<id>` (`create_task_comment`) using the template in [docs/agents/kaneo-comment-protocol.md](../../../docs/agents/kaneo-comment-protocol.md).
2. Move the Kaneo ticket status to `done` (`update_task_status`).
3. Hand back to the user with the `pr` summary, merge SHA, and confirmation that the ticket is `done`.
