---
name: rigix-ticket-format
description: Standardize Kaneo ticket descriptions for Rigix. Use when creating, grooming, or splitting Kaneo tickets so orchestrators and implementing agents have complete acceptance criteria, ADR/spec links, and verification expectations.
---

# Rigix Ticket Description Standard

Use this structure for every Kaneo ticket description. Close the common gaps found in past tickets: missing ADR/spec links, unspecified error/observability standards, and vague test/verification expectations.

## Template

```markdown
### Overview
<1-3 sentences stating what this ticket delivers and why.>

### Context & Standards
- **Specs / ADRs**: <Link relevant `docs/adr/*.md` and `docs/specs/*.md` (e.g., ADR-0006 for error/logging envelopes).>
- **Domain Terms**: <Link `GLOSSARY.md` terms if applicable.>
- **Dependencies**: <Upstream tickets (e.g., `RGX-17`) or external tools required.>

### Acceptance Criteria
- [ ] <Behavioral criterion 1 (observable outcome, not implementation detail).>
- [ ] <Behavioral criterion 2 (include config/env vars like `HOST`/`PORT` if applicable).>
- [ ] <Error handling & observability criterion (e.g., `AppError` mapping, `tracing`, docstrings).>

### Test & Verification Expectations
- **Automated Tests**: <Required unit/integration tests and where they live; note if reusable test helpers/modules are expected.>
- **Live / Target Verification**: <e.g., `cargo clippy --all-targets -- -D warnings`, `pnpm test`, or live emulator/simulator run.>
```

## Rules
- **Behavioral, not prescriptive**: State *what* must hold, not *how* to write internal private functions.
- **Explicit non-functional bars**: Name `clippy`, `tsc`, docstrings (`//!`, `///`), and config env vars upfront so they are not discovered late in review.
- **Never edit existing tickets**: This template is for creating or grooming new tickets; never modify an active ticket's description once claimed.
