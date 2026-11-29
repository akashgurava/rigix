---
name: rigix-ticket-review
description: Audit a Rigix feature branch commit chain, Kaneo ticket comments vs T3 thread, secret leaks, and security posture. Posts a thorough review with suggested fixes and moves the ticket to blocked-on-user. Use before shipping, after Stage 2 Green, or when auditing a ticket/branch.
---

# Rigix Ticket & Branch Review (`/rigix-ticket-review`)

Run an independent, thorough audit of the branch commit chain, Kaneo comments vs T3 thread, secret exposure, and security posture using fresh-context parallel `research` subagents. Post findings and suggested fixes to Kaneo, then park the ticket at `blocked-on-user` ("Waiting for User") for `rigix-ship`.

## Step 1: Gather Inputs Once
1. Capture branch history and diff: `git log main..HEAD --oneline` and `git diff --stat main...HEAD`.
2. Fetch the Kaneo ticket (`kaneo:get_task_by_ticket_id`) and all comments (`kaneo:list_task_comments`).
3. Locate and read the corresponding T3 thread (`t3_thread_search` + `t3_thread_read`).

## Step 2: Spawn 3 Parallel `research` Subagents
Launch all three in parallel with fresh context:

1. **Subagent 1 — Commit Chain, Secret Leaks & Security Auditor**:
   - Inspect **every commit in the branch chain** (`git log -p main..HEAD`) and `git diff main...HEAD`.
   - **Secret Leaks**: Scan every commit patch (including earlier commits later amended/reverted) and untracked/staged files for `.env` files, API keys, tokens, private keys, database passwords/URLs, or hardcoded secrets. Any leak is an automatic `FAIL`.
   - **Security Audit**: Check for `5xx` detail exposure violating `ADR-0006`, missing header/input validation, SQL/command injection risks, permissive CORS/auth bypasses, and `unwrap()` / `expect()` in production paths (`server/src/`).
   - **Standards & Smells**: Check `AGENTS.md`, `GLOSSARY.md`, `docs/adr/`, `docs/agents/targets/*.md`, module/item docstrings (`//!`, `///`, TSDoc), `pub(crate)` visibility, and Fowler code smells.
   - Return rating (`0–10`) and concrete findings with `file:line` or commit SHA + a specific suggested fix for each.

2. **Subagent 2 — Spec, Tests & Git Hygiene Auditor**:
   - Compare `git diff main...HEAD` and `git log main..HEAD --oneline` against the Kaneo Acceptance Criteria and `docs/specs/*.md`.
   - Check for missing acceptance criteria, unrequested scope creep, test quality (behavioral & reusable helpers vs existence-only fluff or altered tests), and commit hygiene (micro-commits, messages `>= 70` chars, or summaries missing the primary deliverable).
   - Return rating (`0–10`) and concrete findings with `file:line` or commit SHA + suggested fix.

3. **Subagent 3 — Kaneo Comments vs T3 Thread Compliance Auditor**:
   - Compare all Kaneo comments (`kaneo:list_task_comments`) against the T3 thread (`t3_thread_read`).
   - Check for:
     - Initiation comment missing `threadName` or `threadId`.
     - Red test comment missing `Test name`, `Tractability`, `Description` (what + why), `Dependency`, or `Location`.
     - Thread conversations, pushbacks, or review decisions missing `### Interaction` comments on Kaneo.
     - Skipped `blocked-on-user` gates, missing `### Predicament` comment when blocked, edited task description, or unauthorized status transitions.
   - Return rating (`0–10`) and concrete findings citing the missing/faulty comment or thread turn + suggested fix.

*(If `docs/` or `docs/adr/` changed in the diff, also run `validate-docs`.)*

## Step 3: Post Thorough Summary & Move to `blocked-on-user`
1. Post a thorough structured review comment via `kaneo:create_task_comment`:

```markdown
### Ticket & Branch Review (`feat/RGX-<id>-<slug>` vs `main`)

| Audit Area | Rating | Status |
| :--- | :--- | :--- |
| Commit Chain & Standards | <x>/10 | <PASS/FAIL> |
| Kaneo vs Thread Compliance | <x>/10 | <PASS/FAIL> |
| Secret Leaks | — | <PASS/FAIL> |
| Security Audit | <x>/10 | <PASS/FAIL> |

**Verdict**: <PASS — Ready for rigix-ship | FAIL — Fixes Recommended>

#### Findings & Suggested Fixes
1. **[<Area>] `<file:line or commit>`**: <What is wrong>
   - **Suggested fix**: <Concrete action `rigix-ship` should apply>
```
*(List `"None — ready to ship."` if zero findings.)*

2. Move the Kaneo ticket to `blocked-on-user` ("Waiting for User") via `kaneo:update_task_status`.
3. Report the summary and suggested actions to the user in chat. Wait for `/rigix-ship` (with or without instructions) before modifying code or merging.
