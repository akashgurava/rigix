# Domain Docs

How autonomous agents consume Rigix domain documentation when exploring the codebase.

## Before exploring, read these

- **`GLOSSARY.md`** at the repo root: Search for relevant terms and read bounded `StartLine`/`EndLine` slices for project-specific vocabulary, core concepts, and explicit anti-synonyms (`_Avoid_`).
- **`docs/adr/`**: Locate and read only the ADRs that touch the domain area you are working in (e.g. storage, UI, or local persistence).
- **`docs/specs/` & `docs/errors.md`**: Check behavioral/schema specs (`openapi.json`) and searchable `ErrorCode` entries on demand rather than pre-loading full files.

## Use the glossary's vocabulary

When naming domain concepts in tasks, proposals, tests, or specifications, adhere strictly to the vocabulary established in `GLOSSARY.md`. If a required concept is absent, record it for addition during domain modeling.

## Flag ADR conflicts

If proposed work contradicts an existing ADR in `docs/adr/`, surface it explicitly rather than silently overriding.
