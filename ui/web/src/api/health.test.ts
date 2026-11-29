// @vitest-environment node
import { afterEach, describe, expect, it, vi } from 'vitest';
import { fetchHealth } from './health';

describe('health API service', () => {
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
    const [request] = fetchMock.mock.calls[0];
    const url = request instanceof Request ? request.url : String(request);
    expect(url).toContain('/api/health');
    expect(result).toEqual({ status: 'ok', timestamp: 1700000000000 });
  });

  it('fetchHealth throws when the server returns an error response', async () => {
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

    await expect(fetchHealth()).rejects.toThrow();
  });
});
