# Domain Docs

How autonomous agents consume Rigix domain documentation when exploring the codebase.

## Doc Layout Boundaries

- **Root (`AGENTS.md`, `GLOSSARY.md`)**: Repo-wide agent operating guidelines, verification commands, and canonical domain vocabulary.
- **Architecture & Contracts (`docs/adr/`, `docs/specs/`, `docs/errors.md`, `docs/CODING_STANDARDS.md`, `docs/project-intentions.md`)**: Settled architectural decisions, behavioral/API specs (`docs/specs/openapi.json`), searchable `ErrorCode` repair guides, coding standards, and project scope.
- **Agent Protocols & Target Guides (`docs/agents/*.md`, `docs/agents/targets/<target>.md`)**: Delivery workflows, Kaneo/review protocols, and platform-specific target guides (conditionally excluded by Copier when a target is disabled per `docs/adr/0005-copier-template-questions-and-conditional-targets.md`).
- **Research Archive (`docs/research/*`)**: Read-only historical notes; consult on demand only and verify claims against live code, `docs/adr/`, and `docs/specs/`.

## Before exploring, read these

- **`GLOSSARY.md`** at the repo root: Search for relevant terms and read bounded `StartLine`/`EndLine` slices for project-specific vocabulary, core concepts, and explicit anti-synonyms (`_Avoid_`).
- **`docs/adr/`**: Locate and read only the ADRs that touch the domain area you are working in (e.g. storage, UI, error/logging, or local persistence).
- **`docs/specs/` & `docs/errors.md`**: Check behavioral/schema specs (`docs/specs/openapi.json`) and searchable `ErrorCode` entries on demand rather than pre-loading full files.

## Use the glossary's vocabulary

When naming domain concepts in tasks, proposals, tests, or specifications, adhere strictly to the vocabulary established in `GLOSSARY.md`. If a required concept is absent, record it for addition during domain modeling.

## Flag ADR conflicts

If proposed work contradicts an existing ADR in `docs/adr/`, surface it explicitly rather than silently overriding.
