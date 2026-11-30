/**
 * Behavioral tests for the root {@link App} component.
 *
 * @module
 */
import { render } from '@solidjs/web';
import { afterEach, describe, expect, it, vi } from 'vitest';
import App from './App';

/** Waits briefly for pending microtasks and fetch promises to settle. */
function flushMicrotasks(): Promise<void> {
  return new Promise((resolve) => setTimeout(resolve, 20));
}

describe('App smoke test', () => {
  afterEach(() => {
    vi.restoreAllMocks();
  });

  it('renders the Rigix web client root', () => {
    vi.stubGlobal(
      'fetch',
      vi.fn().mockResolvedValue(
        new Response(JSON.stringify({ status: 'ok', timestamp: 1732449131 }), {
          status: 200,
          headers: { 'content-type': 'application/json' },
        }),
      ),
    );

    const container = document.createElement('div');
    const dispose = render(() => <App />, container);

    try {
      const heading = container.querySelector('h1');
      if (!heading) {
        throw new Error('Expected <h1> element');
      }
      expect(heading.textContent).toBe('Rigix');
      expect(container.textContent).toContain(
        'Personal infrastructure control plane',
      );
    } finally {
      dispose();
    }
  });

  it('displays a responsive system status card with server health status and timestamp', async () => {
    const timestamp = Math.floor(Date.now() / 1000);
    vi.stubGlobal(
      'fetch',
      vi.fn().mockResolvedValue(
        new Response(JSON.stringify({ status: 'ok', timestamp }), {
          status: 200,
          headers: { 'content-type': 'application/json' },
        }),
      ),
    );

    const container = document.createElement('div');
    const dispose = render(() => <App />, container);

    try {
      await flushMicrotasks();

      const statusCard = container.querySelector(
        '[data-testid="system-status-card"]',
      );
      expect(statusCard).not.toBeNull();
      expect(statusCard?.textContent?.toLowerCase()).toContain('healthy');
      expect(statusCard?.textContent).toContain(String(timestamp));
    } finally {
      dispose();
    }
  });

  it('uses native HTML5 <dialog> or popover element for health details', async () => {
    vi.stubGlobal(
      'fetch',
      vi.fn().mockResolvedValue(
        new Response(JSON.stringify({ status: 'ok', timestamp: 1732449131 }), {
          status: 200,
          headers: { 'content-type': 'application/json' },
        }),
      ),
    );

    const container = document.createElement('div');
    const dispose = render(() => <App />, container);

    try {
      await flushMicrotasks();

      const nativeOverlay = container.querySelector('dialog, [popover]');
      expect(nativeOverlay).not.toBeNull();
    } finally {
      dispose();
    }
  });
});
