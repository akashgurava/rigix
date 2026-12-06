---
name: rigix-ticket-review
description: Use after Stage 2 Green, before /rigix-ship, or when auditing a Rigix ticket/branch. Audits the commit chain, Kaneo comments vs T3 thread, secret leaks, and security posture, posts findings with suggested fixes, and parks the ticket at blocked-on-user.
---

# Rigix Ticket & Branch Review (`/rigix-ticket-review`)

Run an independent audit of every commit in `main..HEAD`, all Kaneo comments vs the T3 thread, secret exposure, and security posture using fresh-context parallel `research` subagents. Post findings and suggested fixes to Kaneo, then park the ticket at `blocked-on-user` ("Waiting for User") for `rigix-ship`.

## Step 1: Gather Inputs Once
1. Capture branch history and diff: `git log main..HEAD --oneline` and `git diff --stat main...HEAD`.
2. Fetch the Kaneo ticket (`kaneo:get_task_by_ticket_id`) and all comments (`kaneo:list_task_comments`).
3. Locate and read the corresponding T3 thread (`t3_thread_search` + `t3_thread_read`).

## Step 2: Run Audits in Parallel
Launch all 3 `research` subagents in parallel with fresh context (and if `docs/` or `docs/adr/` changed in `main..HEAD`, also run `validate-docs`):

1. **Subagent 1 — Commit Chain, Secret Leaks & Security Auditor**:
   - Inspect every commit patch in `git log -p main..HEAD` and `git diff main...HEAD`.
   - **Secret Leaks**: Scan every commit patch (including earlier commits later amended/reverted) and untracked/staged files for `.env` files, API keys, tokens, private keys, database passwords/URLs, or hardcoded secrets. Any leak is an automatic `FAIL`.
   - **Security Audit**: Check for `5xx` detail exposure violating `docs/adr/0006-error-response-and-logging-standards.md`, missing header/input validation, injection risks, permissive CORS/auth bypasses, and `unwrap()` / `expect()` in production paths (`server/src/`).
   - **Standards & Smells**: Check `AGENTS.md`, bounded `GLOSSARY.md` slices, relevant ADRs in `docs/adr/`, the changed target's guide in `docs/agents/targets/`, module/item docstrings (`//!`, `///`, TSDoc), `pub(crate)` visibility, and Fowler code smells.
   - Return rating (`0–10`) and every violation with `file:line` or commit SHA + a specific suggested fix.

2. **Subagent 2 — Spec, Tests & Git Hygiene Auditor**:
   - Compare `git diff main...HEAD` and `git log main..HEAD --oneline` against the Kaneo Acceptance Criteria and `docs/specs/*.md`.
   - Check for missing acceptance criteria, unrequested scope creep, test quality (behavioral assertions and reusable helpers vs trivial existence/boilerplate checks or weakened tests), and commit hygiene (micro-commits, messages `>= 70` chars, missing `RGX-<id>`, or summaries omitting the primary deliverable).
   - Return rating (`0–10`) and every finding with `file:line` or commit SHA + suggested fix.

3. **Subagent 3 — Kaneo Comments vs T3 Thread Compliance Auditor**:
   - Compare every Kaneo comment (`kaneo:list_task_comments`) against the T3 thread (`t3_thread_read`) using the comment schemas and gates defined in `.agent/skills/rigix-implement/SKILL.md`.
   - Account for: initiation comment (`threadName` + `threadId`), Red test comment fields, `### Interaction` comments for every thread decision/pushback, `blocked-on-user` gates, `### Predicament` if blocked, untouched ticket description, and status kept out of `done`.
   - Return rating (`0–10`) and every missing/non-compliant item citing the comment or thread turn + suggested fix.

## Step 3: Post Summary & Move to `blocked-on-user`
1. Sync any missing/stale `### Interaction` comments per `docs/agents/issue-tracker.md` (`## Syncing Thread to Kaneo Comments`).
2. Post the review comment via `kaneo:create_task_comment`:

```markdown
### Ticket & Branch Review (`feat/RGX-<id>-<slug>` vs `main`)

| Audit Area | Rating | Status | Notes |
| :--- | :--- | :--- | :--- |
| Commit Chain & Standards | <x>/10 | <PASS/FAIL> | <1-line reason for any point drop or PASS note> |
| Spec, Tests & Git Hygiene | <x>/10 | <PASS/FAIL> | <1-line reason for any point drop or PASS note> |
| Kaneo vs Thread Compliance | <x>/10 | <PASS/FAIL> | <1-line reason for any point drop or PASS note> |
| Secret Leaks | — | <PASS/FAIL> | <1-line summary> |
| Security Audit | <x>/10 | <PASS/FAIL> | <1-line reason for any point drop or PASS note> |

**Verdict**: <PASS — Ready for rigix-ship | FAIL — Fixes Recommended>

#### Findings & Suggested Fixes
1. **[<Area>] `<file:line or commit>`**: <What is wrong>
   - **Suggested fix**: <Concrete action `rigix-ship` should apply>
```
*(List `"None — ready to ship."` if zero findings.)*

2. Move the Kaneo ticket to `blocked-on-user` ("Waiting for User") via `kaneo:update_task_status`.
3. Report the summary to the user in chat and wait for `/rigix-ship` before modifying code or merging.

## Response Style
- **Token-starter**: Begin directly with the **Audit Summary** table (`Audit Area`, `Rating`, `Status`, `Notes`) and **Verdict** (`PASS — Ready for rigix-ship` | `FAIL — Fixes Recommended`).
- **Layout / Cap**: Follow the table with severity-sorted **Findings & Suggested Fixes** (`file:line` or commit SHA + concrete fix; `"None — ready to ship."` if zero findings).
