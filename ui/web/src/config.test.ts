// @vitest-environment node
import { readFileSync } from 'node:fs';
import { resolve } from 'node:path';
import { describe, expect, it } from 'vitest';

describe('ui/web configuration', () => {
  it('enables TypeScript strict mode in tsconfig.json', () => {
    const tsconfigPath = resolve(import.meta.dirname, '../tsconfig.json');
    const tsconfig = JSON.parse(readFileSync(tsconfigPath, 'utf-8'));

    expect(tsconfig.compilerOptions?.strict).toBe(true);
  });

  it('configures Vite dev server on port 8978 with /api proxy to 8977', async () => {
    const viteConfigModule = await import('../vite.config');
    const config = viteConfigModule.default;

    expect(config.server?.port).toBe(8978);
    expect(config.server?.proxy?.['/api']).toMatchObject({
      target: 'http://localhost:8977',
    });
  });
});
