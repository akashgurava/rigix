---
name: rigix-ticket-review
description: Objectively audit a Rigix feature branch, Kaneo ticket comments, and T3 thread against docs/agents, ADRs, specs, and workflow rules. Use before requesting merge approval, during in-review, or when auditing a ticket/branch for transgressions.
---

# Rigix Ticket & Branch Review (`/rigix-ticket-review`)

Run an independent, multi-axis audit of **changed code (`git diff main...HEAD`)**, **Kaneo ticket state & comments**, and the **associated T3 thread** using fresh-context parallel `research` subagents. Post the synthesized findings to the Kaneo ticket.

## Inputs
- Ticket ID (`RGX-<id>`), active branch (`feat/RGX-<id>-<slug>`), and T3 thread ID (search via `t3_thread_search` if not provided).

## Step 1: Gather Context Once
1. Verify branch diff is non-empty: `git log main..HEAD --oneline` and `git diff --stat main...HEAD`.
2. Fetch the Kaneo ticket (`kaneo:get_task_by_ticket_id`) and all its comments (`kaneo:list_task_comments`).
3. Locate and read the T3 thread (`t3_thread_search` + `t3_thread_read`).

## Step 2: Spawn 3 Parallel `research` Subagents
Start all three in parallel with fresh context:

1. **Subagent 1 — Code, Security & Standards Auditor**:
   - Inspect `git diff main...HEAD` and `git log -p main..HEAD` against `AGENTS.md`, `GLOSSARY.md`, relevant `docs/adr/*.md`, `docs/agents/domain.md`, `docs/agents/targets/*.md`, and Fowler code smells.
   - Check specifically for:
     - **Secrets & Security**: API keys, tokens, private keys, `.env` files, or credentials anywhere in branch commit history (`git log -p main..HEAD`); unsafe `5xx` error leaks (`ADR-0006`), injection risks, or missing input validation. Any leaked secret in history is an automatic `FAIL`.
     - Missing module (`//!`) or item (`///` / TSDoc) docstrings.
     - `unwrap()` / `expect()` in production paths, missing `ADR-0006` error/logging envelopes, or hardcoded host/port/config values.
     - Over-wide visibility (`pub` where `pub(crate)` suffices), glossary violations, or duplicated/dead code.
   - Return rating (`0–10`) and at most 3 concise violations with `file:line` or commit SHA.

2. **Subagent 2 — Spec, Tests & Git Hygiene Auditor**:
   - Compare `git diff main...HEAD` and `git log main..HEAD --oneline` against the Kaneo ticket's Acceptance Criteria and `docs/specs/*.md`.
   - Check specifically for:
     - Missing acceptance criteria or unrequested scope creep.
     - Test anti-patterns: existence/boilerplate fluff instead of behavioral tests, one-off test helpers instead of reusable modules, or altered/weakened tests.
     - Git transgressions: micro-commits, commit summaries `>= 70` chars or describing minor noise instead of the main deliverable, dirty working tree.
   - Return rating (`0–10`) and at most 3 concise findings with `file:line` or commit SHA.

3. **Subagent 3 — Kaneo & Thread Compliance Auditor**:
   - Compare the Kaneo ticket + comments against the T3 thread messages (`t3_thread_read`).
   - Check specifically for protocol transgressions:
     - Missing initiation comment with `threadName` and `threadId`.
     - Red test comment missing `Test name`, `Tractability`, `Description` (what + why), `Dependency`, or `Location`.
     - Thread pushbacks, decisions, or review conversations missing corresponding `### Interaction` comments on Kaneo.
     - Skipped `blocked-on-user` ("Waiting for User") gates, missing `### Predicament` comment when stuck, edited ticket description, or status moved to `done`.
   - Return rating (`0–10`) and at most 3 concise compliance findings citing the comment or thread turn.

*(If `docs/` or `docs/adr/` files changed in the diff, also run `validate-docs`.)*

## Step 3: Synthesize & Comment on Kaneo
1. Aggregate the three axis ratings and top findings without long rants.
2. Determine verdict: **`PASS — Ready for Approval`** (no hard violations) or **`FAIL — Transgressions Found`**.
3. Post a single structured comment via `kaneo:create_task_comment`:

```markdown
### Ticket & Branch Review (`feat/RGX-<id>-<slug>` vs `main`)

| Axis | Rating | Status |
| :--- | :--- | :--- |
| Code, Security & Standards | <x>/10 | <PASS/FAIL> |
| Spec, Tests & Git | <x>/10 | <PASS/FAIL> |
| Kaneo & Thread Compliance | <x>/10 | <PASS/FAIL> |

**Verdict**: <PASS — Ready for Approval | FAIL — Transgressions Found>

#### Key Findings
- **Code, Security & Standards**: <up to 3 one-line items with `file:line` or commit SHA, or None>
- **Spec / Tests / Git**: <up to 3 one-line items, or None>
- **Kaneo / Thread**: <up to 3 one-line items, or None>
```

4. Report the review summary to the user. If `FAIL`, fix transgressions before requesting merge approval.
