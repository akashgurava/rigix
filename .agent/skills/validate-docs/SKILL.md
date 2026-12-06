---
name: validate-docs
description: Use when auditing docs, after major refactors, or before milestones to validate ADRs, specs, skills, and Markdown docs against the codebase using 3 parallel research subagents.
---

# Validate Docs

Run three parallel `research` subagents to audit all ADRs (`docs/adr/`), specs, agent docs, and skills against the codebase, then synthesize their findings into a prioritized report.

## Steps

1. **Dispatch 3 parallel `research` subagents**:
   - **Subagent 1 — Fact Checker**:
     - List files in `docs/adr/`, `docs/`, and `.agent/skills/*/SKILL.md` first, then read bounded `StartLine`/`EndLine` slices alongside `AGENTS.md` and `GLOSSARY.md`.
     - Verify every cited file path, symbol name, crate/package version, header name, env var, and CLI command exists and matches the repo.
     - Report every broken path, nonexistent symbol, or inaccurate claim with exact `file:line` references.
   - **Subagent 2 — Code-to-Doc Consistency**:
     - Search symbols first and read bounded `StartLine`/`EndLine` slices in `server/`, `ui/`, `dev.sh`, and `tests/` to compare implemented behavior against `docs/adr/` and `docs/specs/`.
     - Flag any drift: implemented features missing from ADRs/docs, ADR rules not enforced in code, stale status tags, or stale examples.
   - **Subagent 3 — Doc Quality & Structure**:
     - List target ADRs and Markdown docs first, then read bounded `StartLine`/`EndLine` slices to evaluate duplication, stale sediment, unclear prose, missing concrete examples, and reshuffling/compacting opportunities.
     - Propose concrete merges, splits, or rewrites without modifying files.

2. **Synthesize & Report**:
   - Aggregate findings from all three subagents without modifying repository files until the user confirms which changes to apply.

## Response Style
- **Token-starter**: Begin directly with the ratings table (`Dimension`, `Rating (0–10)`, `Notes`) covering **Fact Accuracy**, **Code-to-Doc Consistency**, **Structure & Clarity**, and **Overall**.
- **Layout / Cap**: Follow the ratings table with every actionable finding grouped by category, ordered by severity descending, formatted as one concise line per finding with exact `file:line` references.
