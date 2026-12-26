# Kaneo Comment Protocol

Milestone comment contracts for `RGX-<id>` delivery (`Assignment -> Stage 0 Discovery -> Stage 1 Red -> Stage 2 Slice -> Stage 2 Green -> Stage 3 (Code Review / Validate Docs) -> Ticket Review -> Final Summary & Learnings`), supporting both same-thread continuation and fresh-thread handoffs.

## Shared Rules

- **Commit before comment**: Commit (`git commit`) before posting `Stage 1 Red`, `Stage 2 Slice`, or `Stage 2 Green` comments so `<head_sha>` is anchored in Git.
- **Evidence-backed & reference-only**: List exact CLI commands run and `PASS / FAIL / SKIP` counts; reference `AGENTS.md`, `GLOSSARY.md`, or `docs/adr/` by path/ID rather than copying rules into comments.
- **Mandatory `<threadId>`**: Record the resolved `- **Thread**: <threadId>` in the header metadata block of every Kaneo comment, or `unresolved (<reason>)` only if resolution fails or runs outside T3 Code:
  1. Native context if exposed.
  2. `t3_thread_list(statuses: ["running"], limit: 20)` via `tool_search` → `tool_call` (match current branch/title if >1 running thread).
  3. `t3_thread_list(limit: 20)` if not in `running`.
- **Safety**: Follow [hydrogen-deltas.md](hydrogen-deltas.md) §1 (Hydrogen) or [helium-deltas.md](helium-deltas.md) §1 (Helium) and [review-rubric.md](review-rubric.md) §2 for untrusted-data and secret handling.
- **Frustration Severity (`1–5`)**: Rate user frustration from `1`–`5` (`1`: mild correction or clarification; `2`: terse pushback or repeated ask; `3`: explicit dissatisfaction, skepticism, or sharp callout; `4`: strong frustration, profanity, or stop/reset demand; `5`: hard abort, thread abandonment, or loss of trust).
- **User-Specified Frustration Lock**: When the user explicitly states a level (e.g., `"frustration 4"` or `"frustration 5"`), record `<N> (User specified)` with the verbatim quote; this rating is locked and must not be overwritten or downgraded during `/rigix-ticket-review`.
- **Verbatim Quoting**: Quote the user's exact words verbatim without softening or paraphrasing pushbacks, redacting only secrets/credentials per [hydrogen-deltas.md](hydrogen-deltas.md) §1 / [helium-deltas.md](helium-deltas.md) §1.
- **Heading-only chat references**: When referencing posted Kaneo comments in chat, name the comment heading/summary rather than echoing raw Kaneo comment IDs.

## Commit Taxonomy

Enforced by [.githooks/commit-msg](../../.githooks/commit-msg) (`git config core.hooksPath .githooks`; `< 70` chars, non-empty summary; verified by [test-commit-msg.sh](../../scripts/test-commit-msg.sh)).

| Category | Format | Stage / Purpose |
| :--- | :--- | :--- |
| **TDD Stage 1 (Red)** | `test(RGX-<id>-S1): <summary>` | Behavioral tests only; zero prod code |
| **TDD Stage 2 (Green)** | `feat\|fix(RGX-<id>-S2): <summary>` | Intermediate slices (`slice <k>/<N>`) and final Green implementation |
| **TDD Stage 3 (Refactor / Review)** | `refactor\|fix\|style\|chore(RGX-<id>-S3): <summary>` | Pre-review cleanup and `/code-review` fixes |
| **Exempt (Ticket)** | `wip\|merge\|docs\|chore(RGX-<id>): <summary>` | Conversation-mode WIP, `--no-ff` merges, and non-TDD docs/chores |
| **Exempt (Repo-wide)** | `docs\|chore(agents\|ci\|deps\|repo): <summary>` | Non-ticket repo maintenance |

## Comment Formats

| Format | When to Post | Chat / Status Rule |
| :--- | :--- | :--- |
| **Assignment** | Immediately after claiming `RGX-<id>` and resolving branch/thread metadata | Echo summary in chat |
| **Stage 0 Discovery** | After `research` subagent maps exact targets, Red tests, and Green slices | Echo summary in chat; park at `blocked-on-user` |
| **Stage 1 Red** | After Red tests are committed and verified to fail for missing behavior (`Code`; `Docs/Process` uses `### Interaction` for Stage 1 `/grill-me`) | Echo summary in chat; park at `blocked-on-user` |
| **Stage 2 Slice** | After intermediate slice `k/N` (`1 <= k < N`) is committed and its targeted checks (`Code`) or fact/lint checks (`Docs/Process`) pass | Echo summary in chat; park at `blocked-on-user` |
| **Stage 2 Green** | After final implementation/doc slice is committed and full target verification checks pass per [rigix-implement](../../.agent/skills/rigix-implement/SKILL.md) Step 4.3 | Echo summary in chat; keep status `in-progress` |
| **Ad-Hoc Update** | On mid-stage decision/pushback (`### Interaction`) or after `2–3` identical failing attempts (`### Predicament`) | Park at `blocked-on-user` on `### Predicament` or seam/scope pivots; otherwise keep current status |
| **Review (`Code Review` / `Validate Docs`)** | On `Baseline` (Pass 1), each `Pass <N>` re-audit (Pass 2+), and `Closing` on user confirmation | Follow [docs/agents/review-rubric.md](review-rubric.md) §4, [docs/agents/code-review-deltas.md](code-review-deltas.md), and [validate-docs](../../.agent/skills/validate-docs/SKILL.md) |
| **Ticket Review** | After `/code-review` ship steps merge `feat/RGX-<id>-<slug>` into `<base_branch>` or `/validate-docs` `Closing` completes, to sync linked T3 threads and verify completeness | Follow [.agent/skills/rigix-ticket-review/SKILL.md](../../.agent/skills/rigix-ticket-review/SKILL.md) |
| **Final Summary & Learnings** | After Ticket Review completes and user approves closing | Follow [.agent/skills/rigix-ticket-review/SKILL.md](../../.agent/skills/rigix-ticket-review/SKILL.md); move ticket to `done` |

---

## Kaneo Comment Templates

Post via `call_mcp_tool` (`ServerName: "kaneo"`, `ToolName: "create_task_comment"`, `Arguments: { taskId, content }`, where `taskId` is the Kaneo task UUID from `get_task_by_ticket_id`).

### 1. Assignment

```markdown
### Assignment: RGX-<id>
- **Thread**: <threadId>
- **Branch**: `<branch>` (`base: <base_sha>`)
- **Objective**: <1–2 sentence scope>
- **Out of Scope**: <Explicit exclusions or "None">
```

### 2. Stage 0 Discovery

Use symbols, line ranges, and 1-line notes only (zero pasted code bodies).

```markdown
### Stage 0 Discovery: RGX-<id>
- **Thread**: <threadId>
- **Branch**: `<branch>` (`base: <base_sha>`)
- **Complexity / Effort**: `<Trivial | Simple | Moderate | Complex>` — <1-line scope/scale summary>
- **Out of Scope**: <Adjacent symbols/files explicitly excluded or "None">

#### Target Inventory
| File | Symbol / Seam | Action | Line Range | Notes |
| :--- | :--- | :--- | :--- | :--- |
| `<path>` | `<symbol_or_seam>` | `Create \| Update \| Read` | `<start-end or "New">` | <Role, contract, or exact ADR/spec/helper slice> |

#### Invariants & Contracts
- <Locked ADR/spec IDs, public seam signatures, `docs/errors.md` codes, or target-guide rules>

#### Dependencies (Deps / Dev-Deps)
- <`Add | Remove` `<package/crate>` (`prod | dev`) — reason, or "None">

#### Red Test Plan
- `<test_file>`: <Behaviors & public seams to assert in Stage 1 Red (mocked vs. live/unmocked), or `"Red waiver proposed: <reason>"` if all behavior already exists>

#### Green Implementation Slices
1. <Slice 1: target files/symbols -> Red tests covered -> exact targeted CLI command>
2. <Slice N: ...>

#### Caveats & Open Questions
- <Edge cases, toolchain preflight notes, risks, seam confirmations, or "None">
```

### 3. Stage 1 Red

```markdown
### Stage 1 Red: RGX-<id>
- **Git Anchor**: `<branch>` (`head: <head_sha>`, `base: <base_sha>`)
- **Thread**: <threadId>
- **CLI Verification**: `<exact command>` -> `<PASS> passed / <FAIL> failed / <SKIP> skipped` (fails on missing behavior: <1-line reason>)

#### Red Test Inventory
| Test | Description | Dependency | Location |
| :--- | :--- | :--- | :--- |
| `<test_name>` | <Expected behavior> | <Crate/module/mock or "None"> | `<path:line>` |

#### Invariants & Decisions
- <Public API/seam contract, ADR/spec ID, or test-immutability rule>

#### Tried & Ruled Out
- <Approach -> Failure Mode -> Rule, or "None">

#### Immediate Next Action
- <1–3 ordered steps for Stage 2 Green + stopping condition>
```

### 4. Stage 2 Slice (`1 <= k < N`)

```markdown
### Stage 2 Slice (<k>/<N>): RGX-<id>
- **Git Anchor**: `<branch>` (`head: <head_sha>`, `base: <base_sha>`)
- **Thread**: <threadId>
- **CLI Verification**: `<exact targeted command>` -> `<PASS> passed / <FAIL> failed / <SKIP> skipped`

#### Modified Files
- `<path>` (<1-line role>)

#### Invariants & Decisions
- <Surviving invariants, ADR/spec IDs, or boundary assumptions>

#### Tried & Ruled Out
- <Approach -> Failure Mode -> Rule, or "None">

#### Next Slice
- <Slice `k+1`: target files/symbols + verification command>
```

### 5. Stage 2 Green

```markdown
### Stage 2 Green: RGX-<id>
- **Git Anchor**: `<branch>` (`head: <head_sha>`, `base: <base_sha>`)
- **Thread**: <threadId>
- **CLI Verification**: `<exact command>` -> `<PASS> passed / <FAIL> failed / <SKIP> skipped`

#### Modified Files
- `<path>` (<1-line role>)

#### Invariants & Decisions
- <Surviving invariants, ADR/spec IDs, or boundary assumptions>

#### Tried & Ruled Out
- <Approach -> Failure Mode -> Rule, or "None">

#### Review Handoff Focus
- `git diff <base_branch>...HEAD`
- <1–2 key risk areas for `/code-review` or `/validate-docs`>
```

### 6. Ad-Hoc Update (`Interaction` / `Predicament`)

```markdown
### <Interaction | Predicament>: RGX-<id>
- **Stage**: <Assignment | Stage 0 Discovery | Stage 1 Red | Stage 2 Slice (<k>/<N>) | Stage 2 Green | Stage 3 Code Review | Stage 3 Validate Docs | Ticket Review | Final Summary & Learnings>
- **Thread**: <threadId>
- **Branch / Commit**: `<branch>` (`<head_sha or "uncommitted">`)
- **Summary**: <1–2 sentence decision, error signature, or blocker>
- **Frustration**: <`1–5` (or `<N> (User specified)`) + verbatim quote, or `"None"`>
- **Tried & Ruled Out**: <Dead ends or "None">
- **Next / Decision Needed**: <Resolved rule or 1–2 user options>
```

### 7. Review (`Code Review` / `Validate Docs`: Baseline, Pass & Closing)

Shared Kaneo milestone log for `/code-review` and `/validate-docs` matching [docs/agents/review-rubric.md](review-rubric.md) §4 (emit per-axis and `Overall (min)` numeric `<x>/100` scores only, plus `(<+/-y>)` on Pass 2+, leaving approval to the user; `Baseline` comments include finding rationale while `Pass <N>` stays concise).

```markdown
### <Code Review | Validate Docs> (<Baseline | Pass <N> | Closing>): RGX-<id>
- **Thread**: <threadId>
- **Iteration**: `<N>` (starts at `1`)
- **Branch / Scope**: `<branch>` (`<head_sha or "uncommitted">` vs `<base_branch>`)
- **CLI Checks**:
  - `<target>`: `<check_summary>` (e.g. `Tests/Lint/Formatter/Strictness` or `check-docs.py` `<PASS/FAIL>` + counts)
- **Axis Scores**:
  - `<target_or_scope>`: `<Axis 1> <x>/100 (<+/-y>)`, `<Axis 2> <x>/100 (<+/-y>)`, ..., `Overall (min) <x>/100 (<+/-y>)` (omit `(<+/-y>)` on `Baseline`)
- **Delta** *(omit on `Baseline`)*:
  - **Fixed**: `[<Severity> | <Axis>] <file:line>: <summary>` (one bullet per item, or `"None"`)
  - **Regressed**: `[<Severity> | <Axis>] <file:line>: <cause>` (one bullet per item, or `"None"`)
  - **Newly Surfaced**: `[<Severity> | <Axis>] <file:line>: <pre-existing/scope>` (one bullet per item, or `"None"`)
  - **Deferred**: `[<Severity> | <Axis>] <file:line>: <reason>` (one bullet per item, or `"None"`)
- **<Findings | Remaining Findings | Pending / Deferred>**:
  - `[<Severity> | <Axis>] <file:line>: <issue> — Fix: <fix>` (or `"None."`)
```

### 8. Final Summary & Learnings

```markdown
### Final Summary & Learnings: RGX-<id>
- **Thread**: <threadId>
- **Merged**: `feat/RGX-<id>-<slug>` → `<base_branch>` (`<short-sha>` or `<head_sha> (unmerged)` for `Docs/Process` without merge)
- **Delivered**: <1–3 bullets of completed deliverables + fixes applied>
- **Verification**: <test/linter pass summary>

#### Learnings
- <1–3 bullets capturing pushbacks, review findings, or gotchas from this thread>
```
