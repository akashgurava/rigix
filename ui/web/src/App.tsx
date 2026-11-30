import type { Component } from 'solid-js';

/**
 * Root application component for the Rigix web client.
 */
const App: Component = () => {
  return (
    <main class="min-h-screen bg-neutral-950 text-neutral-100 flex items-center justify-center p-6">
      <div class="text-center space-y-2">
        <h1 class="text-2xl font-semibold tracking-tight">Rigix</h1>
        <p class="text-sm text-neutral-400">
          Personal infrastructure control plane
        </p>
      </div>
    </main>
  );
};

export default App;
