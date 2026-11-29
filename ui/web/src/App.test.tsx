import { describe, expect, it } from 'vitest';
import { render } from 'solid-js/web';
import App from './App';

describe('App smoke test', () => {
  it('renders the Rigix web client root', () => {
    const container = document.createElement('div');
    const dispose = render(() => <App />, container);

    expect(container.textContent).toContain('Rigix');
    dispose();
  });
});
