import { afterEach, describe, expect, it, vi } from 'vitest';
import { ApiClient } from './client';
import { ServerApiError } from './error';
import { fetchHealth } from './health';

function createTestClient(): ApiClient {
  return new ApiClient({
    baseUrl: 'https://api.example.com',
    sessionId: 'sess-123',
    clientPlatform: 'web',
    clientVersion: '0.1.0',
  });
}

describe('fetchHealth', () => {
  afterEach(() => {
    vi.unstubAllGlobals();
  });

  it('requests /api/health and returns typed { status: "ok", timestamp } on 200', async () => {
    const fetchMock = vi.fn().mockResolvedValue(
      new Response(JSON.stringify({ status: 'ok', timestamp: 1700000000000 }), {
        status: 200,
        headers: { 'Content-Type': 'application/json' },
      }),
    );
    vi.stubGlobal('fetch', fetchMock);

    const result = await fetchHealth(createTestClient());

    expect(fetchMock).toHaveBeenCalledTimes(1);
    const [requestUrl, requestInit] = fetchMock.mock.calls[0] ?? [];
    expect(requestUrl).toBe('https://api.example.com/api/health');
    expect(requestInit?.method).toBe('GET');
    expect(result).toEqual({ status: 'ok', timestamp: 1700000000000 });
  });

  it('throws ServerApiError when the server returns an ErrorBody', async () => {
    const fetchMock = vi.fn().mockResolvedValue(
      new Response(
        JSON.stringify({
          code: 'SYSTEM_TIME_ERROR',
          message: { summary: 'System clock unavailable' },
          origin: null,
          repair_guide: null,
          request_id: 'req-500',
        }),
        {
          status: 500,
          headers: { 'Content-Type': 'application/json' },
        },
      ),
    );
    vi.stubGlobal('fetch', fetchMock);

    await expect(fetchHealth(createTestClient())).rejects.toBeInstanceOf(
      ServerApiError,
    );
  });

  it('rejects when response contains unknown extra keys', async () => {
    const fetchMock = vi.fn().mockResolvedValue(
      new Response(
        JSON.stringify({
          status: 'ok',
          timestamp: 1700000000000,
          extra: 'unexpected',
        }),
        {
          status: 200,
          headers: { 'Content-Type': 'application/json' },
        },
      ),
    );
    vi.stubGlobal('fetch', fetchMock);

    await expect(fetchHealth(createTestClient())).rejects.toThrow();
  });

  it('rejects when response has invalid status or non-integer timestamp', async () => {
    const fetchMock = vi.fn().mockResolvedValue(
      new Response(
        JSON.stringify({
          status: 'degraded',
          timestamp: 123.45,
        }),
        {
          status: 200,
          headers: { 'Content-Type': 'application/json' },
        },
      ),
    );
    vi.stubGlobal('fetch', fetchMock);

    await expect(fetchHealth(createTestClient())).rejects.toThrow();
  });
});
