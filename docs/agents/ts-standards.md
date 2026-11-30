# TypeScript Code Standards (`ui/web`)

## Type Strictness
- `ui/web/tsconfig.json` enforces `strict`, `noUncheckedIndexedAccess`, `exactOptionalPropertyTypes`, `noImplicitOverride`, `noImplicitReturns`, `noFallthroughCasesInSwitch`, and `verbatimModuleSyntax`.
- **Forbid `any`, `unknown`, `undefined`, `as` type assertions, and non-null assertions (`!`).**
- Use `null` (never `undefined`) for explicit absence in data models, function parameters, and API contracts; handle `undefined` from `noUncheckedIndexedAccess` or optional DOM/library APIs immediately at the call site.
- Enforce **strict runtime type assertions** (Zod schemas or explicit type-guard predicates) at all untyped boundaries (network, storage, `JSON.parse`) instead of `unknown` or `as`.

## Linting & Formatting
- Biome (`ui/web/biome.json`) is the single linter and formatter (2-space indentation, single quotes).
- Run `eval "$(fnm env)" && pnpm --filter web lint` (`biome check .`) before committing; use `pnpm --filter web format` or `check` for auto-fixes.

## Documentation
- Every non-generated `.ts`/`.tsx` file must start with a `@module` TSDoc block.
- Add concise TSDoc (`/** ... */`) on all exported types, interfaces, classes, functions, hooks, and components.

## Error Handling & Boundaries
- Validate external payloads (API responses, storage) at runtime with Zod schemas.
- Normalize fetch/HTTP failures into typed `ApiError` subclasses (`ServerApiError`, `HttpError`, `NetworkError`, `InvalidJsonError`); pass `{ cause }` to `Error` only when non-null.

## Testing
- Co-locate unit tests (`*.test.ts`, `*.test.tsx`) using Vitest.
- Cover happy paths, error paths, and boundary conditions (empty payloads, missing fields, non-`Error` throws) with specific assertions (`instanceof`, `cause`, headers, and status codes).

## Generated Code
- Never edit `ui/web/src/api/generated/` manually; regenerate via `pnpm --filter web api:gen`.
