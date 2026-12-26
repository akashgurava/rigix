# Web Presentation Shell Specification

## Status
Partially Implemented (`ui/web` scaffolded; Kubb OpenAPI types/Zod generation and Axum `rust-embed` static embedding implemented; ECharts, TanStack Table, and `idb` pending)

## Problem Statement

Users interacting with self-hosted analytical applications expect responsive, aesthetically modern dashboards with high-density data visualizations and instant post-render interactions. However, traditional web dashboard frameworks frequently suffer from Virtual DOM re-render stutter, large payload bundles, and fragile third-party component library upgrade churn.

## Solution

Rigix provides a pure-presentation Client-Side Rendered (CSR) Solid 2.0 application paired with Tailwind CSS v4, Apache ECharts, and TanStack Table. The interface uses zero third-party component libraries by relying on native modern HTML5 platform standards (`<dialog>`, `popover="auto"`), compile-time contract derivation from `openapi.json`, and a single static export served from the server's embedded web route.

## User Stories

1. As a dashboard viewer, I want fine-grained UI reactivity without Virtual DOM re-render pauses, so that complex dashboards with dozens of widgets remain smooth and responsive.
2. As a data analyst, I want hardware-accelerated interactive charts that handle tens of thousands of data points at 60fps, so that I can pan, zoom, and brush time-series metrics without browser lag.
3. As a dashboard viewer, I want tabular data grids with type-safe sorting, filtering, and pagination, so that I can inspect structured records cleanly.
4. As an application developer, I want all frontend API models derived directly from the backend's OpenAPI contract, so that API contract mismatches are caught at compile time.
5. As an application operator, I want the web client embedded directly in the compiled server binary, so that deploying the application requires running only a single container without a separate frontend web server.
6. As an application developer, I want modal dialogs and dropdown menus built on native HTML5 primitives (`<dialog>` and `popover`), so that the project avoids breaking changes from third-party headless UI packages.
7. As a user across varied devices, I want an interface styled with Tailwind CSS v4 design tokens, so that the presentation is consistent and optimized for dark-mode data density.
8. As an offline web user, I want the client to render existing data from a local IndexedDB cache, so that disconnected boots never show blank screens.
9. As an offline user, I want mutations to enqueue safely in a persistent FIFO queue without optimistic UI drift, so that the client presentation strictly reflects server truth.
10. As a frontend developer, I want fast Hot Module Replacement (HMR) powered by Vite and the Oxc compiler, so that development iteration cycles remain instantaneous.

## Implementation Decisions

See [0002-solid-web-csr.md](../adr/0002-solid-web-csr.md) for the full architectural decisions and rationale.

## Testing Decisions

- **Good Test Definition**: Good frontend tests test user-observable interactions against rendered DOM elements (e.g. verifying dialog visibility upon click, chart canvas container mounting, table sorting triggers), rather than inspecting signal internals or mocking reactive graphs.
- **Modules Tested**:
  - Modal dialog: verifies open/close state synchronization with native `<dialog>`.
  - Native popover: verifies toggle behavior and focus containment.
  - Chart wrapper: verifies mount, resize observer observation, and cleanup disposal.
  - Data table: verifies column rendering, sorting, and pagination controls.
- **Prior Art**: Vitest with `@solidjs/web` (`render`) and DOM testing utilities (optionally `@solidjs/testing-library`).

## Out of Scope

- Server-Side Rendering (SSR) or dynamic Node.js runtime hosting.
- React, Leptos, or WebAssembly (WASM) frontend implementations.
- Client-side business logic, domain calculations, or offline authority.
- Third-party headless UI component dependencies.
