# TypeScript Code Standards (`ui/web`)

## Type Strictness
- Compiler, Biome, and GritQL checks enforced by `pnpm --filter web typecheck` / `lint` are listed under `Tool-Enforced` in [docs/CODING_STANDARDS.md](../CODING_STANDARDS.md) §6.
- **Forbid `unknown` and suppression comments (`@ts-ignore`, `@ts-expect-error`, `@ts-nocheck`, `biome-ignore`, `eslint-disable`).**
- Use `null` (never `undefined`) for explicit absence in data models, function parameters, and API contracts; handle `undefined` from `noUncheckedIndexedAccess` or optional DOM/library APIs immediately at the call site.
- Enforce **strict runtime type assertions** (Zod schemas or explicit type-guard predicates) at all untyped boundaries (network, storage, `JSON.parse`) instead of `unknown` or `as`.
- **Mandatory Explicitness**: Require `readonly` properties and `readonly T[]` on data models/state/interfaces/parameters, and explicit type annotations on plain object literals (e.g., `const cfg: ApiClientConfig = { ... }`, vs. contextually typed arguments or `as const`).
- **Control Flow & Immutability**: Require exhaustive `switch` statements with a `default` `never` check (no `assertNever` helper currently exists in `ui/web/src/`), explicit boolean comparisons (`!== null`, `!== ''`, `> 0`) over truthiness checks, and immutable array methods (`toSorted`, spread) over in-place mutation.
- **DOM Refs**: Type DOM refs as `T | null = null` (e.g., `HTMLDialogElement | null = null`), never `undefined`.

## Linting & Formatting
- Biome (`ui/web/biome.json`) and GritQL rules (`ui/web/no-*.grit`) run via `eval "$(fnm env)" && pnpm --filter web lint` (`biome check .`); use `pnpm --filter web format` or `pnpm --filter web check` for auto-fixes.

## Documentation
- Every non-generated `.ts`/`.tsx` file (including `*.test.ts`/`*.test.tsx`) must start with a `@module` TSDoc block.
- Add concise TSDoc (`/** ... */`) on all exported types, interfaces, classes, functions, hooks, and components.
- Document `@throws {ErrorType} <condition>` in TSDoc for **all** functions, methods, and internal helpers (exported or not) that `throw`, return `Promise.reject`, or call throwing helpers without catching.

## Error Handling & Boundaries
- Normalize fetch/HTTP failures into typed `ApiError` subclasses (`NetworkError`, `InvalidJsonError`, `HttpError`, `ServerApiError`, `SystemTimeError`, `TimestampOverflowError`), calling the base `ApiError` constructor with `cause` (`null` when absent), forwarded via `super(options.message, { cause: options.cause })`.
- Wrap non-`Error` thrown values in `UnexpectedThrownError(value)` (extends `Error`, not `ApiError`).

## Testing
- Co-locate unit tests (`*.test.ts`, `*.test.tsx`) using Vitest.
- Cover happy paths, error paths, and boundary conditions (empty payloads, missing fields, non-`Error` throws) with specific assertions (`instanceof`, `cause`, headers, and status codes).

## Generated Code
- Regenerate OpenAPI client models via `pnpm --filter web api:gen` per [docs/CODING_STANDARDS.md](../CODING_STANDARDS.md) §1.
