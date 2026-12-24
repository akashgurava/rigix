---
name: validate-docs
description: Use when auditing docs changed on the current branch, after major refactors, or before milestones to evaluate ADRs, specs, skills, and Markdown docs, plan conflict-free fixes, and apply approved updates.
---

# Validate Docs

Three-step workflow for documentation affected by `<base_branch>...HEAD` (plus uncommitted working-tree changes): **Step 1: Evaluate** → **Step 2: Plan Fixes (iterative flag-free loop)** → **Step 3: Apply Fixes**. Code docstrings, TSDoc, KDoc, and coding standards are owned by `/code-review`.

## Step 1: Evaluation (Read-Only, Findings Only)
1. **Gather Diff**: Resolve `<base_branch>` (`git symbolic-ref --short refs/remotes/origin/HEAD`, strip `origin/`, fallback `main`). Capture `git diff --name-only <base_branch>...HEAD`, `git diff <base_branch>...HEAD`, `git status --short`, and `git diff HEAD` (uncommitted staged/unstaged edits). If both `<base_branch>...HEAD` and working-tree changes are empty, halt. If bulky, write to `<appDataDir>/brain/<conversation-id>/scratch/validate-docs.diff` and pass that path.
2. **Dispatch 3 Parallel `research` Subagents**: Invoke via `invoke_subagent(TypeName: "research", Workspace: "inherit")` in fresh context (diff and rules only; exclude prior scores, attempt counts, and pass thresholds).
   - **Scoring (`0–100`, parent-computed)**: Reuse [code-review-deltas.md](../../../docs/agents/code-review-deltas.md) Section 4 numeric deductions (`-10/-5/-3/-2/-1`) with doc-specific semantics:
     - `Critical -10`: broken workflow or fact inversion
     - `High -5`: code/contract contradiction or missing required gate
     - `Medium -3`: cross-file duplication, drift, stale sediment, or incomplete brief
     - `Low -2`: phrasing/density nit or minor bloat
     - `Judgement call -1`: unruled preference only
     - `Overall = min(Fact Accuracy, Code-to-Doc & Conformity, Structure & Clarity)`. Omit `PASS`/`FAIL` verdicts from reports.
   - Each subagent brief uses all 4 parts:
   - **Subagent 1 — Fact Checker (`Fact Accuracy`)**:
     - *Objective*: Verify cited file paths, symbol names, crate/package versions, header names, env vars, and CLI commands in changed `AGENTS.md`, `GLOSSARY.md`, `docs/`, and `.agent/skills/*/SKILL.md`.
     - *Output Format*: Severity-sorted `[Severity | Fact Accuracy] file:line: <objective defect>` + `Checked Clean` `file:line` sites (findings and `Checked Clean` sites only; omit scores and fix suggestions).
     - *Tool & Source Guidance*: `rg -n` + `<= 150`-line slices (`server/Cargo.toml`, `ui/web/package.json`, `ui/android/gradle/libs.versions.toml`).
     - *Boundaries*: Read-only (no repo or Kaneo writes); focus strictly on factual verification of citations, paths, symbols, versions, and commands.
   - **Subagent 2 — Code-to-Doc Drift & Harness Conformity (`Code-to-Doc & Conformity`)**:
     - *Objective*: Audit **Reverse Drift** (implemented features missing from `docs/specs/` or `docs/adr/`, stale status tags/examples, `AGENTS.md`/`GLOSSARY.md` consistency) and, when `AGENTS.md`, `docs/agents/`, or `.agent/skills/*/SKILL.md` are touched, **Conformity & Feasibility** against:
       - [gemini-hydrogen.md](../../../docs/research/gemini-hydrogen.md), [t3-code-orchestration.md](../../../docs/research/t3-code-orchestration.md), [agent-harness-patterns.md](../../../docs/research/agent-harness-patterns.md) (incl. 4-part briefs), and [agent-review-objectivity.md](../../../docs/research/agent-review-objectivity.md)
       - [hydrogen-deltas.md](../../../docs/agents/hydrogen-deltas.md) (rule/skill caps, `name`/`description` frontmatter, delta precedence, unambiguous tool/harness steps), [code-review-deltas.md](../../../docs/agents/code-review-deltas.md) (scoring rules), and [issue-tracker.md](../../../docs/agents/issue-tracker.md) (Kaneo routing).
     - *Output Format*: Severity-sorted `[Severity | Code-to-Doc & Conformity] file:line: <objective defect>` + `Checked Clean` `file:line` sites (findings and `Checked Clean` sites only; omit scores and fix suggestions).
     - *Tool & Source Guidance*: `rg -n` + `<= 150`-line slices across diff, `docs/`, `AGENTS.md`, `GLOSSARY.md`.
     - *Boundaries*: Read-only (no repo or Kaneo writes); focus strictly on reverse drift and harness conformity.
   - **Subagent 3 — Doc Quality & Structure (`Structure & Clarity`)**:
     - *Objective*: Evaluate changed `AGENTS.md`, `GLOSSARY.md`, `docs/` (including ADRs and `docs/research/`), and `.agent/skills/*/SKILL.md` for cross-file duplication/overlap (including with [code-review-deltas.md](../../../docs/agents/code-review-deltas.md)), stale sediment, unclear prose, missing concrete examples, and bloat.
     - *Output Format*: Severity-sorted `[Severity | Structure & Clarity] file:line: <objective defect>` + `Checked Clean` `file:line` sites (findings and `Checked Clean` sites only; omit scores and fix suggestions).
     - *Tool & Source Guidance*: `rg -n` + `<= 150`-line slices + [hydrogen-deltas.md](../../../docs/agents/hydrogen-deltas.md) caps.
     - *Boundaries*: Read-only (no repo or Kaneo writes); focus strictly on structure, duplication, clarity, and bloat.
3. **Report & Gate**: Present the parent-computed `0–100` ratings table and severity-sorted findings only, then ask **"Proceed to Step 2: Plan Fixes?"** and wait for approval:

```markdown
| Axis | Rating | Findings | Notes |
| :--- | :--- | :--- | :--- |
| Fact Accuracy | <x>/100 | <count by severity> | <1-line summary> |
| Code-to-Doc & Conformity | <x>/100 | <count by severity> | <1-line summary> |
| Structure & Clarity | <x>/100 | <count by severity> | <1-line summary> |
| Overall (`min`) | <x>/100 | <total> | <1-line summary> |
```

List findings sorted by severity (`- [<Severity> | <Axis>] <file:line>: <objective defect>`, or `"None."` if empty); omit `Checked Clean` sites from chat unless requested.

## Step 2: Plan Fixes (Iterative Flag-Free Loop)
1. **Draft Fix Plan**: Analyze each Step 1 finding and design concrete edits (`file:line` targets and exact changes).
2. **Plan Audit Subagent**: Invoke `invoke_subagent(TypeName: "research", Workspace: "inherit")` in fresh context:
   - *Objective*: Audit the draft fix plan for **Clashes** (conflicting edits or contradictions) and **User Input Needed** (ambiguities or scope decisions).
   - *Output Format*: Separate **Clashes** and **User Input Needed** sections (`None` or exact `file:line` items).
   - *Tool & Source Guidance*: Verify referenced targets via `rg -n` and `<= 150`-line slices.
   - *Boundaries*: Read-only (no repo or Kaneo writes); focus strictly on clashes and open scope decisions.
3. **Report & Iterate**: Output **Summary of Planned Fixes**, **Clashes**, and **User Input Needed**, resolve any flags with the user, and re-run the Plan Audit subagent until `0` flags remain under both sections and the user approves moving to Step 3:

```markdown
### Summary of Planned Fixes
- `<file:line>`: <planned change>

### Clashes
- <Exact conflicts, or "None">

### User Input Needed
- <Ambiguities/scope choices, or "None">
```

## Step 3: Apply Fixes
Apply the approved, flag-free fix plan, then verify:
- **Zero broken relative links** in all touched `.md` files (check each `[...](relative/path)` resolves on disk).
- **Zero stale rubric tokens** across non-research docs: `rg -n ">= ?90|\b0[–-]10\b|\b([0-9]|10)/[1]0\b" AGENTS.md GLOSSARY.md docs/specs/ docs/errors.md docs/agents/ .agent/skills/ docs/CODING_STANDARDS.md docs/adr/`
- **Rule/`SKILL.md` size caps** per [hydrogen-deltas.md](../../../docs/agents/hydrogen-deltas.md): `wc -l -c AGENTS.md docs/agents/*.md docs/agents/targets/*.md .agent/skills/*/SKILL.md`.

Report the applied changes and verification results.
