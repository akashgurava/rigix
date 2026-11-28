---
name: validate-docs
description: Validate ADRs and Markdown docs against the codebase using 3 parallel subagents (fact-checking, code-to-doc consistency, and doc quality/structure). Use when auditing docs, after major refactors, or before milestones.
---

# Validate Docs

Run three parallel `research` subagents to audit all ADRs (`docs/adr/`) and Markdown documentation against the codebase, then synthesize their findings into a single prioritized report.

## Steps

1. **Dispatch 3 parallel `research` subagents**:
   - **Subagent 1 — Fact Checker**:
     - Read all files in `docs/adr/` and `docs/` (plus root `AGENTS.md`, `GLOSSARY.md`).
     - Verify every cited file path, symbol name, crate/package version, header name, env var, and CLI command exists and matches the repo.
     - Report any broken paths, nonexistent symbols, or inaccurate claims with exact `file:line` references.
   - **Subagent 2 — Code-to-Doc Consistency**:
     - Compare implemented behavior in `server/`, `ui/`, and `copier.yml` against the decisions in `docs/adr/` and `docs/specs/`.
     - Flag any drift: implemented features missing from ADRs, ADR rules not enforced in code, or stale examples.
   - **Subagent 3 — Doc Quality & Structure**:
     - Evaluate all ADRs and Markdown docs for duplication, stale sediment, unclear prose, missing concrete examples, and reshuffling/compacting opportunities.
     - Propose concrete merges, splits, or rewrites without modifying files.

2. **Synthesize & Report**:
   - Provide a **comprehensive summary with ratings across the board** (one rating per category: **Fact Accuracy**, **Code-to-Doc Consistency**, **Structure & Clarity**, plus an **Overall** rating).
   - Under each category, list **at most 3 regression/issue examples**, each summarized into a **single concise statement** with `file:line` reference (no long explanations or rants).
   - Do not edit files until the user confirms which changes to apply.
