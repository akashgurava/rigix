# Rigix Ticket Description Standard

Use this structure when authoring or grooming Kaneo ticket descriptions so implementing agents have unambiguous acceptance criteria, architectural links, and verification targets.

## Template

```markdown
### Overview
<1-3 sentences stating what this ticket delivers and why.>

### Context & Standards
- **Target(s)**: <Affected repo targets: `server/`, `ui/web/`, `ui/android/`, etc.>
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
- **Authoring only**: Use this template for new or unstarted tickets; leave active claimed ticket descriptions untouched.
