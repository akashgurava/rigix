---
name: ts-review
description: Review TypeScript code in ui/web across three parallel tracks: test exhaustiveness, reusability and code standards, and strictness audit for loose typing. Use when asked to review TypeScript code or run /ts-review.
---

# TypeScript Review (`ts-review`)

Audit `ui/web/src/` (excluding `ui/web/src/api/generated/`) across three parallel tracks, then combine their findings into one report.

## Parallel Dispatch

In one parallel turn, launch two `research` subagents (`invoke_subagent`) and run the strictness script directly via `run_command` (scoring Tracks 1–2 from `10`, deducting `-2` per High finding and `-1` per Medium finding, floored at `0`; use `rg -n` search-first and `<= 150`-line slices):

1. **Test Exhaustiveness Reviewer** (`research` subagent)
   - Scope: all `*.test.ts` and `*.test.tsx` files in `ui/web/src/` (excluding `ui/web/src/api/generated/`).
   - Reference: read `docs/agents/ts-standards.md` and `docs/agents/targets/web.md`.
   - Evaluate happy paths, error paths, boundary conditions (empty payloads, missing fields, non-`Error` throws), and assertion specificity (`instanceof`, `cause`, headers, status codes).
   - Output: a score out of 10 (`X/10`) and a severity-sorted list of gaps with `file:line` references (no strengths section).

2. **Reusability & Code Standards Reviewer** (`research` subagent)
   - Scope: all non-generated `*.ts` and `*.tsx` files in `ui/web/src/` (excluding `ui/web/src/api/generated/`).
   - Reference: read `docs/agents/ts-standards.md` and `docs/agents/targets/web.md`.
   - Evaluate modularity, duplication, naming, type design, `@module` and exported TSDoc coverage, `@throws {ErrorType}` TSDoc on **all** functions/methods (exported and internal) that throw, reject, or call throwing helpers, Zod runtime boundary validation, `ApiError` normalization, Biome conventions, and Rust-like strictness (`readonly` data, exhaustive `switch` with `assertNever`, explicit boolean comparisons, no in-place mutations or suppression comments).
   - Output: a score out of 10 (`X/10`) and a severity-sorted list of improvements with `file:line` references (no strengths section).

3. **Strictness Audit** (`run_command` in parent agent)
   - Run `bash .agent/skills/ts-review/scripts/find-loose-ts.sh` via `run_command`.
   - Output: total occurrence count (production vs. tests) and a severity-sorted, grouped list from `find-loose-ts.sh` (`PROD: LOOSE_TYPES`, `PROD: ESCAPE_HATCHES`, `PROD: THROWS_AND_CATCHES`, and `TESTS: LOOSE_TYPES` only), with the parent agent cross-referencing `PROD: THROWS_AND_CATCHES` against Track 2's findings to flag missing `@throws` or untyped handling (`High`: `any`, `as`, `!`, `unknown`, escape hatches, undocumented `throw`/`catch`; `Medium`: `undefined`, `?:`, `?.`, `??`, `?`).

## Response Style
- **Token-starter**: Begin directly with the scores summary table (`Track`, `Score`, `Notes`).
- **Layout / Cap**: Present the three tracks together:
  1. Summary table (`Test Exhaustiveness` `X/10`, `Reusability & Code Standards` `X/10`, `Strictness Audit` total count).
  2. Severity-sorted findings per track with `file:line` references (no strengths section).
