---
name: rigix-commit
description: Stage and commit changes in Rigix with strict quality and message discipline. Use when committing Red tests, Green implementations, review fixes, or doc updates so commits stay atomic, clean, and under 70 characters.
---

# Rigix Commit Protocol (`/rigix-commit`)

Create clean, stage-level commits that summarize the primary deliverable accurately.

## When to Commit
- Commit only at clean logical boundaries (`Stage 1: Red`, `Stage 2: Green`, `Review fixes`) or when the user explicitly requests a commit.
- Keep intermediate edits in the working tree; consolidate micro-edits into one stage commit before staging.

## Pre-Commit Checks
1. Inspect `git status` and `git diff` to verify only ticket-scoped files are modified.
2. Check changed files for:
   - **Secrets & credentials**: No `.env` files, API keys, tokens, private keys, connection strings with passwords, or hardcoded auth secrets in `git diff` or untracked files to be staged. Stop and remove/rotate before staging if found.
   - Module (`//!`) and public/internal item (`///` or TSDoc) docstrings on new code.
   - Zero `unwrap()` / `expect()` in production paths (`server/src/`).
   - Stage-appropriate test state:
     - **Red**: new tests compile and fail for the expected missing behavior.
     - **Green / Fix**: full test suite and linters (`cargo clippy --all-targets -- -D warnings`, `cargo test`, or `pnpm test` / `tsc`) pass with zero warnings.
3. Unstage or exclude unrelated/scratch files.

## Commit Message Format
Stage target files and commit in one atomic command:

```bash
git add <files> && git commit -m "<type>(RGX-<id>): <primary deliverable>"
```

- **Length**: Summary line strictly `< 70` characters.
- **Content**: Name the **primary feature or milestone** (e.g. `feat(RGX-16): add health endpoint`), never incidental side edits.
- **Types**: `test` (Stage 1 Red), `feat` (Stage 2 Green), `fix` (review/bug fixes), `docs` (ADRs, specs, agent docs), `chore` (tooling/config).
