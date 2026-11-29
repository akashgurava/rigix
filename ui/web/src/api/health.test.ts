// @vitest-environment node
import { afterEach, describe, expect, it, vi } from 'vitest';
import { ApiError } from './client';
import { fetchHealth } from './health';

describe('health API service (strict Zod validation)', () => {
  afterEach(() => {
    vi.unstubAllGlobals();
  });

  it('fetchHealth returns typed { status: "ok", timestamp: number } on 200', async () => {
    const mockPayload = { status: 'ok', timestamp: 1700000000000 };
    const fetchMock = vi.fn().mockResolvedValue(
      new Response(JSON.stringify(mockPayload), {
        status: 200,
        headers: { 'Content-Type': 'application/json' },
      }),
    );
    vi.stubGlobal('fetch', fetchMock);

    const result = await fetchHealth();

    expect(fetchMock).toHaveBeenCalledTimes(1);
    const [request] = fetchMock.mock.calls[0] ?? [];
    const url = request instanceof Request ? request.url : String(request);
    expect(url).toContain('/api/health');
    expect(result).toEqual({ status: 'ok', timestamp: 1700000000000n });
  });

  it('fetchHealth rejects when response contains unknown extra keys (.strict())', async () => {
    const fetchMock = vi.fn().mockResolvedValue(
      new Response(JSON.stringify({ status: 'ok', timestamp: 1700000000000, extra: 'unexpected' }), {
        status: 200,
        headers: { 'Content-Type': 'application/json' },
      }),
    );
    vi.stubGlobal('fetch', fetchMock);

    await expect(fetchHealth()).rejects.toThrow();
  });

  it('fetchHealth rejects when response has invalid status or non-integer timestamp', async () => {
    const fetchMock = vi.fn().mockResolvedValue(
      new Response(JSON.stringify({ status: 'degraded', timestamp: 12.34 }), {
        status: 200,
        headers: { 'Content-Type': 'application/json' },
      }),
    );
    vi.stubGlobal('fetch', fetchMock);

    await expect(fetchHealth()).rejects.toThrow();
  });

  it('fetchHealth throws ApiError when the server returns an error response', async () => {
    const errorPayload = {
      code: 'SYSTEM_TIME_ERROR',
      message: { short: 'Clock unavailable' },
    };
    const fetchMock = vi.fn().mockResolvedValue(
      new Response(JSON.stringify(errorPayload), {
        status: 500,
        headers: { 'Content-Type': 'application/json' },
      }),
    );
    vi.stubGlobal('fetch', fetchMock);

    await expect(fetchHealth()).rejects.toBeInstanceOf(ApiError);
  });
});
