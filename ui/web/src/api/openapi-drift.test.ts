// @vitest-environment node
import { execFileSync } from 'node:child_process';
import { resolve } from 'node:path';
import { describe, expect, it } from 'vitest';

describe('OpenAPI generated client drift check', () => {
  it('ui/web/src/api/generated matches docs/specs/openapi.json without drift', () => {
    const webRoot = resolve(import.meta.dirname, '../..');

    execFileSync('pnpm', ['run', 'api:gen'], { cwd: webRoot, stdio: 'pipe' });

    const diff = execFileSync('git', ['status', '--porcelain', '--', 'ui/web/src/api/generated'], {
      cwd: resolve(webRoot, '../..'),
      encoding: 'utf-8',
    });

    expect(diff.trim()).toBe('');
  });
});
