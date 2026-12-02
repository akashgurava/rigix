---
name: ts-review
description: Review TypeScript code in ui/web across three parallel tracks: test exhaustiveness, reusability and code standards, and strictness audit for loose typing. Use when asked to review TypeScript code or run /ts-review.
---

# TypeScript Review (`ts-review`)

Launch three parallel `research` subagents to audit `ui/web/src/` (excluding `src/api/generated/`), then combine their findings into one report.

## Parallel Subagent Dispatch

Invoke all three subagents in parallel:

1. **Test Exhaustiveness Reviewer**
   - Scope: all `*.test.ts` and `*.test.tsx` files in `ui/web/src/`.
   - Evaluate edge cases, error paths, boundary conditions, and assertion specificity.
   - Output: a score out of 10 (`X/10`) and a concise list of gaps only (no strengths section).

2. **Reusability & Code Standards Reviewer**
   - Scope: all non-generated `*.ts` and `*.tsx` files in `ui/web/src/` (excluding `src/api/generated/`).
   - Evaluate modularity, duplication, naming, type design, and adherence to project standards.
   - Output: a score out of 10 (`X/10`) and a concise list of improvements only (no strengths section).

3. **Strictness Audit**
   - Run `.agent/skills/ts-review/scripts/find-loose-ts.sh` via `run_command`.
   - Output: grouped list of every `undefined`, `unknown`, `?`, `??`, `as`, and `null` occurrence with file paths and line numbers (excluding `src/api/generated/`).

## Response Style
- **Token-starter**: Begin directly with the scores summary table (`Track`, `Score`, `Notes`).
- **Layout / Cap**: Present the three tracks together:
  1. Summary table (`Test Exhaustiveness` `X/10`, `Reusability & Code Standards` `X/10`, `Loose Typing Audit` count).
  2. Severity-sorted findings per track with `file:line` references (no strengths section).
