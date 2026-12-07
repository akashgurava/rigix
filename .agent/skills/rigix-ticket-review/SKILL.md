---
name: rigix-ticket-review
description: Use after Stage 2 Green, before /rigix-ship, or when auditing a Rigix ticket/branch. Audits the commit chain, Kaneo comments vs T3 thread, secret leaks, and security posture, posts findings with suggested fixes, and parks the ticket at blocked-on-user.
---

# Rigix Ticket & Branch Review (`/rigix-ticket-review`)

Run an independent audit of every commit in `main..HEAD`, all Kaneo comments vs the T3 thread, secret exposure, and security posture using fresh-context parallel `research` subagents. Post findings and suggested fixes to Kaneo, then park the ticket at `blocked-on-user` ("Waiting for User") for `rigix-ship`.

## Step 1: Gather Inputs Once
1. Verify `git rev-parse main` resolves and capture non-empty branch history/diff (`git log main..HEAD --oneline` and `git diff --stat main...HEAD`); halt and report if `main..HEAD` has no diff.
2. Fetch the Kaneo ticket (`kaneo:get_task_by_ticket_id`) and all comments (`kaneo:list_task_comments`).
3. Locate and read the corresponding T3 thread (`t3_thread_search` + bounded `t3_thread_read`).

## Step 2: Run Audits in Parallel
Read the `code-review` skill once to copy its Standards smell baseline, then launch all 4 `research` subagents in parallel with fresh context (and if `docs/` or `docs/adr/` changed in `main..HEAD`, also run `validate-docs`), keeping **Standards** and **Spec** separate so neither axis masks the other:

1. **Subagent 1 — `code-review` Standards Auditor**:
   - Run the **Standards** axis from `code-review` on `git diff main...HEAD` against `AGENTS.md`, `docs/CODING_STANDARDS.md`, bounded `GLOSSARY.md` slices, relevant `docs/adr/*.md`, target guides (`docs/agents/targets/*.md`, `docs/agents/ts-standards.md`), docstrings (`//!`, `///`, TSDoc), `pub(crate)` visibility, and the 12-smell Fowler baseline pasted from `code-review` (hard standard breaches vs labelled judgement calls, repo overrides baseline, skip linter-enforced items).
   - Return rating (`0–10`) and every violation with `file:line` + a specific suggested fix.

2. **Subagent 2 — `code-review` Spec, Tests & Git Hygiene Auditor**:
   - Run the **Spec** axis from `code-review` (`git diff main...HEAD` and `git log main..HEAD --oneline` against Kaneo ACs and `docs/specs/*.md`: missing/partial ACs, scope creep, and implemented-but-wrong behavior quoting the spec/AC line), plus test quality (behavioral assertions vs weakened/trivial checks) and commit hygiene (micro-commits, summaries `>= 70` chars, missing `RGX-<id>`, or summaries missing the primary deliverable).
   - Return rating (`0–10`) and every finding with `file:line` or commit SHA + suggested fix.

3. **Subagent 3 — Commit Chain, Secret Leaks & Security Auditor**:
   - Inspect every commit patch in `git log -p main..HEAD` and untracked/staged files for `.env` files, API keys, tokens, private keys, database passwords/URLs, or hardcoded secrets (any leak is an automatic `FAIL`).
   - Audit security: `5xx` detail exposure violating `docs/adr/0006-error-response-and-logging-standards.md`, missing header/input validation, injection risks, permissive CORS/auth bypasses, and `unwrap()` / `expect()` in production paths (`server/src/`).
   - Return rating (`0–10`) and every violation with `file:line` or commit SHA + suggested fix.

4. **Subagent 4 — Kaneo Comments vs T3 Thread Compliance Auditor**:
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
