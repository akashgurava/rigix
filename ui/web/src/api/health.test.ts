import { afterEach, describe, expect, it, vi } from 'vitest';
import { createApiClient } from './client';
import { fetchHealth } from './health';

describe('fetchHealth', () => {
  afterEach(() => {
    vi.restoreAllMocks();
  });

  it('returns validated HealthResponse with a SafeInt number timestamp', async () => {
    const fetchMock = vi.fn<typeof fetch>().mockResolvedValue(
      new Response(JSON.stringify({ status: 'ok', timestamp: 1700000000000 }), {
        status: 200,
        headers: { 'content-type': 'application/json' },
      }),
    );
    vi.stubGlobal('fetch', fetchMock);

    const client = createApiClient({
      baseUrl: '',
      sessionId: 'sess-abc',
      clientPlatform: 'web',
      clientVersion: '0.1.0',
    });

    const health = await fetchHealth(client);
    expect(health).toEqual({ status: 'ok', timestamp: 1700000000000 });
    expect(typeof health.timestamp).toBe('number');
  });

  it('rejects invalid or out-of-range HealthResponse payloads', async () => {
    const fetchMock = vi.fn<typeof fetch>().mockResolvedValue(
      new Response(
        JSON.stringify({ status: 'ok', timestamp: 9007199254740992 }),
        {
          status: 200,
          headers: { 'content-type': 'application/json' },
        },
      ),
    );
    vi.stubGlobal('fetch', fetchMock);

    const client = createApiClient({
      baseUrl: '',
      sessionId: 'sess-abc',
      clientPlatform: 'web',
      clientVersion: '0.1.0',
    });

    await expect(fetchHealth(client)).rejects.toThrow();
  });
});
