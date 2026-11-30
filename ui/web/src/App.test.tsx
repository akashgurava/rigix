import { render } from '@solidjs/web';
import { describe, expect, it } from 'vitest';
import App from './App';

describe('App smoke test', () => {
  it('renders the Rigix web client root', () => {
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
});
