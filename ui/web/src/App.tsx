/**
 * Root application UI and system status card for the Rigix web client.
 *
 * @module
 */
import type { Component } from 'solid-js';
import { ApiClientProvider } from './api/ApiClientProvider';
import { clientOs } from './api/generated/types/ClientOs';
import { clientPlatform } from './api/generated/types/ClientPlatform';
import { HealthProvider, useHealth } from './api/HealthProvider';

/**
 * Displays the current server health status, timestamp, and a native `<dialog>` for details.
 */
const SystemStatusCard: Component = () => {
  const { state, checkNow } = useHealth();
  let dialogRef: HTMLDialogElement | null = null;

  return (
    <section
      data-testid="system-status-card"
      class="w-full max-w-md rounded-xl border border-neutral-800 bg-neutral-900/80 p-5 shadow-lg space-y-4"
    >
      <div class="flex items-center justify-between gap-3">
        <div class="space-y-1">
          <h2 class="text-sm font-medium text-neutral-300">System Status</h2>
          <p class="text-lg font-semibold capitalize text-neutral-100">
            {state.status}
          </p>
        </div>
        <button
          type="button"
          onClick={() => dialogRef?.showModal()}
          class="rounded-lg border border-neutral-700 bg-neutral-800 px-3 py-1.5 text-xs font-medium text-neutral-200 hover:bg-neutral-700 transition-colors"
        >
          Details
        </button>
      </div>

      <div class="flex items-center justify-between text-xs text-neutral-400 border-t border-neutral-800 pt-3">
        <span>Server Timestamp</span>
        <span class="font-mono text-neutral-200">
          {state.lastTimestamp !== null ? String(state.lastTimestamp) : '—'}
        </span>
      </div>

      <dialog
        ref={(el) => {
          dialogRef = el;
        }}
        class="m-auto rounded-xl border border-neutral-800 bg-neutral-900 p-6 text-neutral-100 shadow-2xl backdrop:bg-black/60 max-w-sm w-full"
      >
        <div class="space-y-4">
          <div class="flex items-center justify-between">
            <h3 class="text-base font-semibold">Health Details</h3>
            <button
              type="button"
              onClick={() => dialogRef?.close()}
              class="rounded-md px-2 py-1 text-xs text-neutral-400 hover:bg-neutral-800 hover:text-neutral-200"
            >
              Close
            </button>
          </div>
          <dl class="space-y-2 text-sm">
            <div class="flex justify-between">
              <dt class="text-neutral-400">Status</dt>
              <dd class="font-medium capitalize">{state.status}</dd>
            </div>
            <div class="flex justify-between">
              <dt class="text-neutral-400">Timestamp</dt>
              <dd class="font-mono">
                {state.lastTimestamp !== null
                  ? String(state.lastTimestamp)
                  : '—'}
              </dd>
            </div>
          </dl>
          <div class="flex justify-end gap-2 pt-2">
            <button
              type="button"
              onClick={() => void checkNow()}
              class="rounded-lg bg-neutral-100 px-3 py-1.5 text-xs font-medium text-neutral-950 hover:bg-neutral-200 transition-colors"
            >
              Refresh
            </button>
          </div>
        </div>
      </dialog>
    </section>
  );
};

/**
 * Root application component for the Rigix web client.
 */
const App: Component = () => {
  return (
    <ApiClientProvider
      config={{
        baseUrl:
          typeof window !== 'undefined'
            ? window.location.origin
            : 'http://localhost:8978',
        sessionId: 'web-session',
        clientPlatform: clientPlatform.web,
        clientOs: clientOs.browser,
        clientVersion: '0.1.0',
      }}
    >
      <HealthProvider>
        <main class="min-h-screen bg-neutral-950 text-neutral-100 flex flex-col items-center justify-center p-6 gap-6">
          <div class="text-center space-y-2">
            <h1 class="text-2xl font-semibold tracking-tight">Rigix</h1>
            <p class="text-sm text-neutral-400">
              Personal infrastructure control plane
            </p>
          </div>
          <SystemStatusCard />
        </main>
      </HealthProvider>
    </ApiClientProvider>
  );
};

export default App;
