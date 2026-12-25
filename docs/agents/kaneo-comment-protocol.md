# Kaneo Comment Protocol

Milestone comment contracts for `RGX-<id>` delivery (`Assignment -> Stage 0 Discovery -> Stage 1 Red -> Stage 2 Slice -> Stage 2 Green -> Stage 3 Code Review -> Ticket Review -> Final Summary & Learnings`), supporting both same-thread continuation and fresh-thread handoffs.

## Shared Rules

- **Commit before comment**: Commit (`git commit`) before posting `Stage 1 Red`, `Stage 2 Slice`, or `Stage 2 Green` comments so `<head_sha>` is anchored in Git.
- **Evidence-backed & reference-only**: List exact CLI commands run and `PASS / FAIL / SKIP` counts; reference `AGENTS.md`, `GLOSSARY.md`, or `docs/adr/` by path/ID rather than copying rules into comments.
- **Mandatory `<threadId>`**: Every Kaneo comment, without exception, must include `- **Thread**: <threadId>` at the top. Resolve it in order: (1) native context if exposed, (2) `t3_thread_list(statuses: ["running"], limit: 20)` via `tool_search` → `tool_call` (match current branch/title if >1 running thread), (3) `t3_thread_list(limit: 20)` if not in `running`. Never stamp `unavailable` as a shortcut; only if resolution fails or runs outside T3 Code, record `unresolved (<reason>)`.
- **Safety**: Follow [hydrogen-deltas.md](hydrogen-deltas.md) & [issue-tracker.md](issue-tracker.md) for untrusted-data and secret handling.
- **No raw comment IDs in chat**: When referencing posted Kaneo comments in chat, name the comment heading/summary rather than echoing raw Kaneo comment IDs.

## Comment Formats

| Format | When to Post | Chat / Status Rule |
| :--- | :--- | :--- |
| **Assignment** | Immediately after claiming `RGX-<id>` and resolving branch/thread metadata | Echo summary in chat |
| **Stage 0 Discovery** | After `research` subagent maps exact targets, Red tests, and Green slices | Echo summary in chat; park at `blocked-on-user` |
| **Stage 1 Red** | After Red tests are committed and verified to fail for missing behavior | Echo summary in chat; park at `blocked-on-user` |
| **Stage 2 Slice** | After intermediate Green slice `k/N` (`1 <= k < N`) is committed and its targeted checks pass | Echo summary in chat; park at `blocked-on-user` |
| **Stage 2 Green** | After final Green implementation is committed and the full test suite passes | Echo summary in chat; keep status `in-progress` |
| **Ad-Hoc Update** | On mid-stage decision/pushback (`### Interaction`) or after `2–3` identical failing attempts (`### Predicament`) | Park at `blocked-on-user` on `### Predicament` or seam/scope pivots; otherwise keep current status |
| **Code Review** | On first `/code-review` invocation (baseline) and once on user confirmation (closing) | Follow [docs/agents/code-review-deltas.md](code-review-deltas.md) |
| **Ticket Review** | When auditing a ticket/branch (`<base_branch>...HEAD`) | Follow [.agent/skills/rigix-ticket-review/SKILL.md](../../.agent/skills/rigix-ticket-review/SKILL.md) |
| **Final Summary & Learnings** | After merging `feat/RGX-<id>-<slug>` into `<base_branch>` during `/rigix-ship` | Follow [.agent/skills/rigix-ship/SKILL.md](../../.agent/skills/rigix-ship/SKILL.md); move ticket to `done` |

---

## Kaneo Comment Templates

Post via `call_mcp_tool` (`ServerName: "kaneo"`, `ToolName: "create_task_comment"`, `Arguments: { taskId, content }`, where `taskId` is the Kaneo task UUID from `get_task_by_ticket_id`). For `Thread`, follow the **Mandatory `<threadId>`** resolution order above (never stamp `unavailable` without running `t3_thread_list`).

### 1. Assignment

```markdown
### Assignment: RGX-<id>
- **Thread**: <threadId>
- **Branch**: `<branch>` (`base: <base_sha>`)
- **Objective**: <1–2 sentence scope>
- **Out of Scope**: <Explicit exclusions or "None">
```

### 2. Stage 0 Discovery

Use symbols, line ranges, and 1-line notes only—no pasted source blocks.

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
- `<test_file>`: <Behaviors & public seams to assert in Stage 1 Red>

#### Green Implementation Slices
1. <Slice 1: target files/symbols -> Red tests covered -> targeted CLI check>
2. <Slice N: ...>

#### Caveats & Open Questions
- <Edge cases, risks, seam confirmations, or "None">
```

### 3. Stage 1 Red

```markdown
### Stage 1 Red: RGX-<id>
- **Git Anchor**: `<branch>` (`head: <head_sha>`, `base: <base_sha>`)
- **Thread**: <threadId>
- **CLI Verification**: `<exact command>` -> `<PASS> passed / <FAIL> failed / <SKIP> skipped` (fails on missing behavior: <1-line reason>)

#### Red Test Inventory
| Test | Tractability | Description | Dependency | Location |
| :--- | :--- | :--- | :--- | :--- |
| `<test_name>` | `Trivial \| Simple \| Moderate \| Complex` | <Expected behavior> | <Crate/module/mock or "None"> | `<path:line>` |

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
- `git diff <base_branch>...<head_sha>`
- <1–2 key risk areas for `/code-review` and `/rigix-ticket-review`>
```

### 6. Ad-Hoc Update (`Interaction` / `Predicament`)

```markdown
### <Interaction | Predicament>: RGX-<id>
- **Stage**: <Assignment | Stage 0 Discovery | Stage 1 Red | Stage 2 Slice (<k>/<N>) | Stage 2 Green | Stage 3 Code Review | Ticket Review | Final Summary & Learnings>
- **Thread**: <threadId>
- **Branch / Commit**: `<branch>` (`<head_sha or "uncommitted">`)
- **Summary**: <1–2 sentence decision, error signature, or blocker>
- **Tried & Ruled Out**: <Dead ends or "None">
- **Next / Decision Needed**: <Resolved rule or 1–2 user options>
```

### 7. Code Review (Baseline & Closing)

Kaneo milestone logs matching [docs/agents/code-review-deltas.md](code-review-deltas.md) Section 5 (never emit an overall `PASS`/`FAIL` verdict; Closing scores must come from fresh-context post-fix re-runs, or the clean baseline run when `Iterations: 0`).

```markdown
### Code Review (Baseline): RGX-<id>
- **Thread**: <threadId>
- **Branch / Scope**: `<branch>` (`<head_sha or "uncommitted">` vs `<base_branch>`)
- **CLI Checks**:
  - `<target>`: Tests `<PASS/FAIL>`, Lint `<PASS/FAIL>`, Formatter `<PASS/FAIL>`, Strictness `<PASS/FAIL>` (<command/counts>)
- **Subagent Scores**:
  - `<target>`: Standards `<x>/100`, Spec `<x>/100`, Docs `<x>/100` (<1-line summary each>)
- **Findings**:
  - `[<Severity> | <Axis>] <file:line>: <issue> — Fix: <fix>` (or `"None."`)
```

```markdown
### Code Review (Closing): RGX-<id>
- **Thread**: <threadId>
- **Branch / Scope**: `<branch>` (`<head_sha or "uncommitted">` vs `<base_branch>`)
- **Iterations**: `<N>` (`0` if clean on first pass)
- **CLI Checks**:
  - `<target>`: Tests `PASS`, Lint `PASS`, Formatter `PASS`, Strictness `PASS` (<command/counts>)
- **Subagent Scores (Fresh Re-Run / Clean Baseline)**:
  - `<target>`: Standards `<x>/100`, Spec `<x>/100`, Docs `<x>/100` (<1-line summary each>)
- **Fixes Applied & Handoff**:
  - `<1-line summary per fix>` (or `"Clean on first pass."`); Ready for `/rigix-ticket-review`
```

### 8. Final Summary & Learnings

```markdown
### Final Summary & Learnings: RGX-<id>
- **Thread**: <threadId>
- **Merged**: `feat/RGX-<id>-<slug>` → `<base_branch>` (`<short-sha>`)
- **Delivered**: <1–3 bullets of completed deliverables + fixes applied>
- **Verification**: <test/linter pass summary>

#### Learnings
- <1–3 bullets capturing pushbacks, review findings, or gotchas from this thread>
```
