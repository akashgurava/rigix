# TypeScript Code Standards (`ui/web`)

## Type Strictness
- Compiler, Biome (`ui/web/biome.json`), and GritQL (`ui/web/no-*.grit`) checks enforced by `AGENTS.md` Web commands (`typecheck` / `lint`, plus `format` / `check` in `ui/web/package.json`) are listed under `Tool-Enforced` in [docs/CODING_STANDARDS.md](../CODING_STANDARDS.md) §6.
- Narrow untyped boundaries (network, storage, `JSON.parse`) with **strict runtime type assertions** (Zod schemas or explicit type-guard predicates) and fix underlying type errors instead of leaving values unnarrowed as `unknown` or bypassing types with suppression comments (`@ts-ignore`, `@ts-expect-error`, `@ts-nocheck`, `biome-ignore`, `eslint-disable`).
- Use `null` (never `undefined`) for explicit absence in data models, function parameters, and API contracts; handle `undefined` from `noUncheckedIndexedAccess` or optional DOM/library APIs immediately at the call site.
- **Mandatory Explicitness**: Require `readonly` properties and `readonly T[]` on data models/state/interfaces/parameters, and explicit type annotations on plain object literals (e.g., `const cfg: ApiClientConfig = { ... }`, vs. contextually typed arguments or `as const`).
- **Control Flow & Immutability**: Require exhaustive `switch` statements with a `default` `never` check, explicit boolean comparisons (`!== null`, `!== ''`, `> 0`) over truthiness checks, and immutable array methods (`toSorted`, spread) over in-place mutation.
- **DOM Refs**: Type DOM refs as `T | null = null` (e.g., `HTMLDialogElement | null = null`), never `undefined`.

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
