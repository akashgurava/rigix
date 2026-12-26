# Domain Docs

How autonomous agents consume Rigix domain documentation when exploring the codebase.

## Doc Layout Boundaries

- **Root (`AGENTS.md`, `GLOSSARY.md`)**: Repo-wide agent operating guidelines, verification commands, and canonical domain vocabulary.
- **Architecture & Contracts (`docs/adr/`, `docs/specs/`, `docs/errors.md`, `docs/CODING_STANDARDS.md`, `docs/project-intentions.md`)**: Settled architectural decisions, behavioral/API specs (`docs/specs/openapi.json`), searchable `ErrorCode` repair guides, coding standards, and project scope.
- **Agent Protocols & Target Guides (`docs/agents/*.md`, `docs/agents/targets/<target>.md`)**: Delivery workflows, Kaneo/review protocols, and platform-specific target guides (conditionally excluded by Copier when a target is disabled per `docs/adr/0005-copier-template-questions-and-conditional-targets.md`).
- **Research Archive (`docs/research/*`)**: Read-only historical notes; consult on demand only and verify claims against live code, `docs/adr/`, and `docs/specs/`.

## Before exploring, read these

Follow [AGENTS.md](../../AGENTS.md) search-first and bounded-slice rules across:
- **`GLOSSARY.md`** (project-specific vocabulary and explicit anti-synonyms `_Avoid_`).
- **`docs/CODING_STANDARDS.md`** (cross-target contracts, error-boundary invariants, and tool/review boundaries).
- **`docs/adr/`** (only ADRs touching the domain area under change).
- **`docs/specs/` & `docs/errors.md`** (behavioral/schema contracts and searchable `ErrorCode` entries).

## Use the glossary's vocabulary

When naming domain concepts in tasks, proposals, tests, or specifications, adhere strictly to the vocabulary established in `GLOSSARY.md`. If a required concept is absent, record it for addition during domain modeling.

## Flag ADR conflicts

If proposed work contradicts an existing ADR in `docs/adr/`, surface it explicitly rather than silently overriding.
