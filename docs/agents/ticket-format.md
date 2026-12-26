# Rigix Ticket Description Standard

Use this structure when authoring or grooming Kaneo ticket descriptions so implementing agents have unambiguous acceptance criteria, architectural links, and verification targets.

## Template

```markdown
### Overview
<1-3 sentences stating what this ticket delivers and why.>

### Context & Standards
- **Work Mode**: <`Research` | `Design` | `Implementation` | `Docs/Process`>
- **Target Seams**: <`<= 2` public seams/modules (e.g., `GET /api/health`, `HealthViewModel` + `HealthView`); see Sizing & Split Rules below.>
- **Target(s)**: <Affected repo targets: `server/`, `ui/web/`, `ui/android/`, `ui/apple/`, etc.>
- **Specs / ADRs**: <Link relevant `docs/adr/*.md` and `docs/specs/*.md` (e.g., `docs/adr/0006-error-response-and-logging-standards.md` for server endpoints).>
- **Domain Terms**: <Link `GLOSSARY.md` terms if applicable.>
- **Dependencies**: <Upstream tickets (`RGX-<id>`), expected `prod`/`dev` crate/package changes, or "None".>

### Out of Scope
- <Explicitly excluded behaviors, adjacent modules, or follow-up work (or "None").>

### Acceptance Criteria
- [ ] <Observable behavioral outcome.>
- [ ] <Configuration/runtime criterion (e.g. env vars, ports, CLI flags) if applicable.>
- [ ] <Error handling, observability, and documentation criterion matching the target's ADRs.>

### Test & Verification Expectations
- **Automated Tests**: <Required unit/integration tests, expected test modules/reusable helpers, and subdir test command.>
- **Live / Target Verification**: <e.g., `cargo clippy --all-targets -- -D warnings` in `server/`, `pnpm --filter web lint`, `test` & `typecheck` in `ui/web/`, or live emulator/simulator run.>
```

## Rules
- **Title length**: Keep ticket titles concise and strictly `<= 80` characters.
- **Behavioral criteria**: Specify *what* must hold externally rather than prescribing internal private function signatures.
- **Explicit non-functional bars**: Name required linters (`clippy`, `biome`, `typecheck`), docstrings (`//!`, `///`, TSDoc), and env config upfront.
- **Authoring only**: Use this template for new or unstarted tickets; see [issue-tracker.md](issue-tracker.md) (`Non-Diffable Description Gate`) for active ticket descriptions.

## Sizing & Split Rules
- **Seam-based sizing (no count caps)**: Size tickets by `Work Mode` and `Target Seams` (`<= 2`). Do not set test-count, LOC, or commit-count caps.
- **Seam definition & exemptions**: A **seam** is a public module boundary, API endpoint/contract, CLI subcommand, UI screen/view-model pair, or (for `Docs/Process`) `1` cohesive doc or ADR+spec pair (`<= 2–3` files). Parent/epic trackers and mechanical cross-target/link sweeps are exempt from the `<= 2` seam cap.
- **Single ticket with slices vs. splitting**: Keep sequential steps within one target—and mechanical, uniform cross-platform propagations—in one ticket using Stage 2 `k/N` slices (see [kaneo-comment-protocol.md](kaneo-comment-protocol.md)). Split into separate tickets when a target requires non-trivial target-specific feature, UI, or design work, or when work spans different `Work Mode` values.
- **Mandatory split triggers**: Split into separate Kaneo tickets whenever any trigger fires at authoring time or during Stage 0 Discovery:
  1. **Mixed work modes**: Combines `/research` or `/grill-me` design with implementation, or combines policy/doc overhauls with code/linter changes.
  2. **Non-trivial cross-target fan-out**: Modifies an upstream contract/schema and requires non-trivial target-specific feature, UI, or design work across multiple client targets.
  3. **Seam count > 2**: Identifies `> 2` distinct `Target Seams` outside the explicit exemptions above.
  4. **Mid-flight seam creep**: An `### Interaction` introduces a new seam/module outside the ticket's original `Target Seams` (including any seam previously placed in `Out of Scope`).
- **Mid-flight spin-off branching & edges**: Always branch spun-off tickets from `<base_branch>` (e.g., `main`), never from the active feature branch. Add a Kaneo `blocks` edge (via `create_task_relation`) only when the spin-off is an upstream code/contract blocker; spin off **docs/process/policy/skill** follow-ups discovered during a coding ticket as **independent** tickets (no `blocks` edge on the coding ticket).
