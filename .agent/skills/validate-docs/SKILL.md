---
name: validate-docs
description: Use when auditing docs changed on the current branch, after major refactors, or before milestones to evaluate ADRs, specs, skills, and Markdown docs, plan conflict-free fixes, and apply approved updates.
---

# Validate Docs

Three-step workflow for documentation affected by `<base_branch>...HEAD` (plus uncommitted working-tree changes): **Step 1: Evaluate** → **Step 2: Plan Fixes (iterative flag-free loop)** → **Step 3: Apply Fixes**. Code docstrings, TSDoc, KDoc, and coding standards are owned by `/code-review`.

## Step 1: Evaluation (Read-Only, No Fix Suggestions)
1. **Gather Diff**: Resolve `<base_branch>` (`git symbolic-ref --short refs/remotes/origin/HEAD`, strip `origin/`, fallback `main`). Capture `git diff --name-only <base_branch>...HEAD`, `git diff <base_branch>...HEAD`, `git status --short`, and `git diff` (uncommitted). If empty, halt. If bulky, write to `<appDataDir>/brain/<conversation-id>/scratch/validate-docs.diff` and pass that path.
2. **Dispatch 3 Parallel `research` Subagents**: Invoke via `invoke_subagent(TypeName: "research", Workspace: "inherit")` following [code-review-deltas.md](../../../docs/agents/code-review-deltas.md) Section 4 & Section 5.1 (parent-computed `0–100` scoring). Subagents must report **only** objective findings + `Checked Clean` `file:line` sites—**no self-scores or fix suggestions**:
   - **Subagent 1 — Fact Checker (`Fact Accuracy`)**:
     - *Objective*: Verify cited file paths, symbol names, crate/package versions, header names, env vars, and CLI commands in changed `AGENTS.md`, `GLOSSARY.md`, `docs/`, and `.agent/skills/*/SKILL.md`.
     - *Output*: Severity-sorted `[Severity | Fact Accuracy] file:line: <objective defect>` + `Checked Clean` `file:line` sites (no score).
     - *Guidance & Boundaries*: `rg -n` + `<= 150`-line slices (`server/Cargo.toml`, `ui/web/package.json`, `ui/android/gradle/libs.versions.toml`); read-only; no fix proposals.
   - **Subagent 2 — Code-to-Doc Drift & Harness Conformity (`Code-to-Doc & Conformity`)**:
     - *Objective*: Audit **Reverse Drift** (implemented features missing from `docs/specs/` or `docs/adr/`, stale status tags/examples, `AGENTS.md`/`GLOSSARY.md` consistency) and, when `AGENTS.md`, `docs/agents/`, or `.agent/skills/*/SKILL.md` are touched, **Conformity & Feasibility** against `docs/research/{gemini-hydrogen,t3-code-orchestration,agent-harness-patterns,agent-review-objectivity}.md` and `docs/agents/hydrogen-deltas.md` (budgets, `name`/`description` frontmatter, 4-part briefs, scoring/delta precedence, valid tool/MCP/Kaneo routing, unambiguous steps).
     - *Output*: Severity-sorted `[Severity | Code-to-Doc & Conformity] file:line: <objective defect>` + `Checked Clean` `file:line` sites (no score).
     - *Guidance & Boundaries*: `rg -n` + `<= 150`-line slices across diff, `docs/`, `AGENTS.md`, `GLOSSARY.md`; read-only; skip code docstrings/TSDoc/KDoc/standards; no fix proposals.
   - **Subagent 3 — Doc Quality & Structure (`Structure & Clarity`)**:
     - *Objective*: Evaluate changed ADRs, Markdown docs, and skills for cross-file duplication/overlap (including with `docs/agents/code-review-deltas.md`), stale sediment, unclear prose, missing concrete examples, and bloat.
     - *Output*: Severity-sorted `[Severity | Structure & Clarity] file:line: <objective defect>` + `Checked Clean` `file:line` sites (no score).
     - *Guidance & Boundaries*: `rg -n` + `<= 150`-line slices + `docs/agents/hydrogen-deltas.md` caps; read-only; no fix proposals.
3. **Report & Gate**: Present the parent-computed `0–100` ratings table and severity-sorted findings only, then ask **"Proceed to Step 2: Plan Fixes?"** and wait for approval:

```markdown
| Axis | Rating | Findings | Notes |
| :--- | :--- | :--- | :--- |
| Fact Accuracy | <x>/100 | <count by severity> | <1-line summary> |
| Code-to-Doc & Conformity | <x>/100 | <count by severity> | <1-line summary> |
| Structure & Clarity | <x>/100 | <count by severity> | <1-line summary> |
| Overall (`min`) | <x>/100 | <total> | <1-line summary> |
```

## Step 2: Plan Fixes (Iterative Flag-Free Loop)
1. **Draft Fix Plan**: Analyze each Step 1 finding and design concrete edits (`file:line` targets and exact changes).
2. **Plan Audit Subagent**: Invoke `invoke_subagent(TypeName: "research", Workspace: "inherit")` in fresh context:
   - *Objective*: Audit the draft fix plan for **Clashes** (conflicting edits or contradictions) and **User Input Needed** (ambiguities or scope decisions).
   - *Output*: **Clashes** and **User Input Needed** (`None` or exact `file:line` items).
   - *Guidance & Boundaries*: Verify referenced targets via `rg -n` and `<= 150`-line slices; read-only; no file edits.
3. **Report & Iterate**: Output **Summary of Planned Fixes** and **Flags Raised** (or `"None"`), resolve any flags with the user, and re-run the Plan Audit subagent until `0` flags remain and the user approves moving to Step 3:

```markdown
### Summary of Planned Fixes
- `<file:line>`: <planned change>

### Flags Raised
- <Clash / User Input Needed, or "None">
```

## Step 3: Apply Fixes
Apply the approved, flag-free fix plan, verify zero broken relative links, zero stale rubric tokens (`rg -n ">= 90|0–10[^0]|<x>/10[^0]" docs/agents/ .agent/skills/`), and doc/skill size caps (`< 500` lines / `< 24 KB`), then report the applied changes.
