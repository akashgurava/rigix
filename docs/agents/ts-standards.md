# TypeScript Code Standards (`ui/web`)

## Type Strictness
- `ui/web/tsconfig.json` enforces `strict`, `noUncheckedIndexedAccess`, `exactOptionalPropertyTypes`, `noImplicitOverride`, `noImplicitReturns`, `noFallthroughCasesInSwitch`, `noPropertyAccessFromIndexSignature`, `allowUnreachableCode: false`, `allowUnusedLabels: false`, and `verbatimModuleSyntax`.
- **Forbid `any`, `unknown`, `undefined`, `as` type assertions, non-null assertions (`!`), and suppression comments (`@ts-ignore`, `@ts-expect-error`, `@ts-nocheck`, `biome-ignore`).**
- Use `null` (never `undefined`) for explicit absence in data models, function parameters, and API contracts; handle `undefined` from `noUncheckedIndexedAccess` or optional DOM/library APIs immediately at the call site.
- Enforce **strict runtime type assertions** (Zod schemas or explicit type-guard predicates) at all untyped boundaries (network, storage, `JSON.parse`) instead of `unknown` or `as`.
- **Mandatory Explicitness**: Require `readonly` properties and `readonly T[]` on data models/state/interfaces/parameters, explicit type annotations on pure object initializers (e.g., `const cfg: ApiClientConfig = { ... }`, as opposed to contextually typed arguments or `as const` literals), DOM refs typed with `| null = null` (e.g., `HTMLDialogElement | null = null`, never `undefined`), exhaustive `switch` statements with `default: assertNever(...)`, explicit boolean comparisons (`!== null`, `!== ''`, `> 0`) instead of truthiness checks, and immutable array methods (`toSorted`, spread) over in-place mutation.

## Linting & Formatting
- Biome (`ui/web/biome.json`) is the single linter and formatter (2-space indentation, single quotes, `noExplicitAny`, `noNonNullAssertion`, `noDoubleEquals`, `noParameterAssign`, `useConst`).
- Run `eval "$(fnm env)" && pnpm --filter web lint` (`biome check .`) before committing; use `pnpm --filter web format` or `check` for auto-fixes.

## Documentation
- Every non-generated `.ts`/`.tsx` file (including `*.test.ts`/`*.test.tsx`) must start with a `@module` TSDoc block.
- Add concise TSDoc (`/** ... */`) on all exported types, interfaces, classes, functions, hooks, and components.
- Document `@throws {ErrorType} <condition>` in TSDoc for **all** functions, methods, and internal helpers (exported or not) that `throw`, return `Promise.reject`, or call throwing helpers without catching.

## Error Handling & Boundaries
- Validate external payloads (API responses, storage) at runtime with Zod schemas.
- Normalize fetch/HTTP failures into typed `ApiError` subclasses (`ServerApiError`, `HttpError`, `NetworkError`, `InvalidJsonError`); pass `{ cause }` to `Error` only when non-null.

## Testing
- Co-locate unit tests (`*.test.ts`, `*.test.tsx`) using Vitest.
- Cover happy paths, error paths, and boundary conditions (empty payloads, missing fields, non-`Error` throws) with specific assertions (`instanceof`, `cause`, headers, and status codes).

## Generated Code
- Never edit `ui/web/src/api/generated/` manually; regenerate via `pnpm --filter web api:gen`.
