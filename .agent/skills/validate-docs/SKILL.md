---
name: validate-docs
description: Use when auditing docs changed on the current branch, after major refactors, or before milestones to validate ADRs, specs, skills, and Markdown docs against the codebase using 3 parallel research subagents.
---

# Validate Docs

Audit documentation and docstrings affected by `<base_branch>..HEAD` using three parallel `research` subagents, then synthesize their findings into a prioritized report.

## Step 1: Gather Branch Diff (Parent)
1. Resolve `<base_branch>` (`git symbolic-ref --short refs/remotes/origin/HEAD`, strip `origin/`, fallback `main`) and capture `git diff --name-only <base_branch>...HEAD` + `git diff <base_branch>...HEAD` (offloading large diffs to a scratch file if needed); halt if `<base_branch>..HEAD` has no diff.

## Step 2: Dispatch 3 Parallel `research` Subagents
Pass the changed-file list and diff from Step 1 to all three `research` subagents (use `rg -n` search-first and `<= 150`-line slices):

1. **Subagent 1 — Fact Checker**:
   - Inspect changed files in `docs/adr/`, `docs/specs/`, `docs/agents/`, and skills (`.gemini/skills/*/SKILL.md`, `.agents/skills/*/SKILL.md`, `.agent/skills/*/SKILL.md`) alongside `AGENTS.md` and `GLOSSARY.md`.
   - Verify every cited file path, symbol name, crate/package version (`server/Cargo.toml`, `ui/web/package.json`, `ui/android/gradle/libs.versions.toml`), header name, env var, and CLI command exists and matches the repo.
   - Return exact `file:line` references for every broken path, nonexistent symbol, or inaccurate claim.

2. **Subagent 2 — Per-Platform Code-to-Doc Consistency**:
   - Compare implemented behavior in `<base_branch>..HEAD` against `docs/adr/`, `docs/specs/`, and `docs/agents/` per modified target:
     - **Rust (`server/`)**: `docs/CODING_STANDARDS.md`, `//!`/`///` docstrings, and `docs/adr/` error/API contracts.
     - **Web (`ui/web/`)**: `docs/agents/targets/web.md`, `docs/agents/ts-standards.md`, `@module`/exported/`@throws` TSDoc.
     - **Android (`ui/android/`)**: `docs/agents/targets/android.md` and KDoc.
     - **Agent Docs & Skills**: `docs/agents/hydrogen-deltas.md` and `AGENTS.md` / `GLOSSARY.md` consistency.
   - Flag drift (implemented features missing from docs, ADR rules unenforced in code, stale status tags/examples) with exact `file:line` references.

3. **Subagent 3 — Doc Quality & Structure**:
   - Evaluate changed ADRs, Markdown docs, and skills for duplication, stale sediment, unclear prose, missing concrete examples, and reshuffling/compacting opportunities.
   - Propose concrete merges, splits, or rewrites with exact `file:line` references without modifying files.

## Step 3: Synthesize & Report
Aggregate findings from all three subagents without modifying repository files until the user confirms which changes to apply.

## Response Style
- **Token-starter**: Begin directly with the ratings table (`Dimension`, `Rating (0–10)`, `Notes`) covering **Fact Accuracy**, **Code-to-Doc Consistency**, **Structure & Clarity**, and **Overall**.
- **Layout / Cap**: Follow the table with severity-sorted findings (`file:line` + 1-line fix):

```markdown
| Dimension | Rating (0–10) | Notes |
| :--- | :--- | :--- |
| Fact Accuracy | 9/10 | 1 stale path in `docs/agents/issue-tracker.md` |
| Overall | 9/10 | Minor fact fix needed |

1. **[High | Fact Accuracy] `docs/agents/issue-tracker.md:10`**: Cited path missing — update to `docs/agents/ticket-format.md`.
```
