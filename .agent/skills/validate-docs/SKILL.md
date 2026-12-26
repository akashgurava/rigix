---
name: validate-docs
description: Audit Markdown docs (AGENTS.md, GLOSSARY.md, docs/, .agent/skills/) or companion scripts on a branch diff, target paths, or full repo.
---

# Validate Docs

Iterative, read-only-first audit and fix loop for repository Markdown documentation and companion doc-check/skill `scripts/`. Code, tests, and code docstrings (`server/`, `ui/`) are owned by `/code-review`.

**Standards**: Evaluate against `writing-for-agents` (`~/.gemini/config/skills/writing-for-agents/SKILL.md` + `SKILL-MECHANICS.md`) with repo `*-deltas.md` ([hydrogen-deltas.md](../../../docs/agents/hydrogen-deltas.md), [helium-deltas.md](../../../docs/agents/helium-deltas.md)) and [review-rubric.md](../../../docs/agents/review-rubric.md) overriding on any conflict. Exclude `docs/research/*` from mandatory rewrites; consult it only on demand to verify factual claims.

## 1. Scope & Deterministic Pre-Flight

1. **Resolve Scope**:
   - **Branch diff (default)**: Follow [review-rubric.md](../../../docs/agents/review-rubric.md) §1 to resolve `<base_branch>`, gather `<base_branch>...HEAD`, uncommitted `git diff HEAD`, and untracked files from `git status --short`, filtered to `.md` files and companion doc/skill `scripts/`.
   - **Target-path / repo-wide mode**: When given explicit paths or asked for a repo-wide audit, target those tracked `.md` and companion script files directly.
   - Halt if no target files match. Offload bulky diffs to `<appDataDir>/brain/<conversation-id>/scratch/validate-docs.diff`.
2. **Run Deterministic Checks First**: Before dispatching subagents, run [check-docs.py](../../../scripts/check-docs.py) on `<target_files>` (explicit non-`.md` companion scripts are skipped automatically; no args = whole repo excluding `docs/research/*`; `--include-research` to opt in; `--check-urls` for network URL liveness; `--self-test` for fixtures) and pass its full output to both subagents:
   - `uv run --script scripts/check-docs.py <target_files>`
   - Reports all `FAIL`/`WARN` findings before exiting `1` on `FAIL` (`0` on `WARN`-only, zero auto-mutation).

## 2. Parallel Subagent Audit (Fresh Context)

Dispatch **2 parallel `research` subagents** per [review-rubric.md](../../../docs/agents/review-rubric.md) §2–3 (fresh context, `0–100` parent-computed deductions only):

1. **Fact & Code-to-Doc Drift (`Fact & Drift`)**:
   - *Skip (tool-enforced)*: Relative links, `#L` bounds, `#heading` slugs, backticked paths & `./dev.sh` / `pnpm --filter web` subcommands, and URL liveness (when `--check-urls` ran).
   - *Objective*: Verify semantic factual accuracy (claims, versions, baselines), symbol names, env vars, companion script behavior, and **reverse drift** (implemented features missing from `docs/specs/` or `docs/adr/`, `AGENTS.md`/`GLOSSARY.md` consistency). Consult `docs/research/*` only on demand to verify claims.
   - *Output Format*: Severity-sorted `[Severity | Fact & Drift] file:line: <objective defect> — Rule: <cited rule> — Fix: <1-line fix hint>` + `Checked Clean` `file:line` sites.
   - *Tool & Source Guidance*: `rg -n` + `<= 150`-line slices across target files, `server/Cargo.toml`, `ui/web/package.json`, `ui/android/gradle/libs.versions.toml`, `ui/apple/Package.swift`, and `scripts/`.
   - *Boundaries*: Read-only (no repo or Kaneo writes); focus strictly on factual accuracy and code-to-doc drift.

2. **Writing-for-Agents & Structure (`Structure & Clarity`)**:
   - *Skip (tool-enforced)*: Byte/line/token caps (aggregate rules token budget runs in whole-repo mode only), `SKILL.md`/`.agents/rules/` frontmatter keys, `*-deltas.md` standalone/code-block/heading parity, ADR `## Status`/`## Context`, Kaneo template `<threadId>`, stale rubric tokens, secret leaks, exact duplicate lines, and bullet word count.
   - *Objective*: Audit target `.md` files (excluding `docs/research/*`) and companion scripts against `writing-for-agents`, [hydrogen-deltas.md](../../../docs/agents/hydrogen-deltas.md) §3, [helium-deltas.md](../../../docs/agents/helium-deltas.md) §3, [review-rubric.md](../../../docs/agents/review-rubric.md), [kaneo-comment-protocol.md](../../../docs/agents/kaneo-comment-protocol.md), [issue-tracker.md](../../../docs/agents/issue-tracker.md), and `docs/agents/targets/*.md` for:
     - Context leaks (chat meta-commentary, internal rationale, or ticket-specific exceptions in global docs), bare negative traps (`Do NOT` / `Never` without positive framing), and trailing action prompts.
     - Semantic duplication, guardrail preservation on rewrites, stale sediment, unclear prose ("why" vs actionable rule), missing concrete examples, and bloat.
   - *Output Format*: Severity-sorted `[Severity | Structure & Clarity] file:line: <objective defect> — Rule: <cited rule> — Fix: <1-line fix hint>` + `Checked Clean` `file:line` sites.
   - *Tool & Source Guidance*: `rg -n` + `<= 150`-line slices + pre-flight size/link output.
   - *Boundaries*: Read-only (no repo or Kaneo writes); focus strictly on structure, conformity, duplication, and clarity.

## 3. Scoring, Iterative Pass Loop & Circuit Breaker

Resolve `RGX-<id>` from branch (`feat/RGX-<id>-<slug>`), commit messages, or user input (run standalone with no Kaneo writes if none). Apply [review-rubric.md](../../../docs/agents/review-rubric.md) §3–4 (`Fact & Drift`, `Structure & Clarity`, `Overall (min)`, iterative pass loop, [kaneo-comment-protocol.md](../../../docs/agents/kaneo-comment-protocol.md) §7 `### Validate Docs (<Baseline | Pass <N> | Closing>): RGX-<id>` comments when `RGX-<id>` is active, 5-part chat echo, and **3-pass** circuit breaker).
