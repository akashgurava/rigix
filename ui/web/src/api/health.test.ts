import { afterEach, describe, expect, it, vi } from 'vitest';
import { ApiClient } from './client';
import { ApiError, SystemTimeError, TimestampOverflowError } from './error';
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

  it('throws SystemTimeError when the server returns SYSTEM_TIME_ERROR', async () => {
    const fetchMock = vi.fn().mockResolvedValue(
      new Response(
        JSON.stringify({
          code: 'SYSTEM_TIME_ERROR',
          message: {
            short: 'Server clock error',
            extra: 'SystemTime before UNIX_EPOCH',
          },
          origin: 'SERVER.ROUTE_HANDLER.HEALTH.SYS_TIME',
          repair_guide: null,
          request_id: 'req-500-time',
        }),
        {
          status: 500,
          headers: { 'Content-Type': 'application/json' },
        },
      ),
    );
    vi.stubGlobal('fetch', fetchMock);

    const err = await fetchHealth(createTestClient()).catch((e: unknown) => e);
    expect(err).toBeInstanceOf(SystemTimeError);
    expect(err).toBeInstanceOf(ApiError);
    if (err instanceof SystemTimeError) {
      expect(err.status).toBe(500);
      expect(err.code).toBe('SYSTEM_TIME_ERROR');
      expect(err.message).toBe('Server clock error');
      expect(err.extra).toBe('SystemTime before UNIX_EPOCH');
      expect(err.origin).toBe('SERVER.ROUTE_HANDLER.HEALTH.SYS_TIME');
      expect(err.requestId).toBe('req-500-time');
      expect(err.repairGuide).toBeNull();
    }
  });

  it('throws TimestampOverflowError when the server returns TIMESTAMP_OVERFLOW', async () => {
    const fetchMock = vi.fn().mockResolvedValue(
      new Response(
        JSON.stringify({
          code: 'TIMESTAMP_OVERFLOW',
          message: {
            short: 'Timestamp overflow',
            extra: 'Millis exceeded SafeInt bounds',
          },
          origin: 'SERVER.ROUTE_HANDLER.HEALTH.SAFE_INT_OVERFLOW',
          repair_guide: null,
          request_id: 'req-500-overflow',
        }),
        {
          status: 500,
          headers: { 'Content-Type': 'application/json' },
        },
      ),
    );
    vi.stubGlobal('fetch', fetchMock);

    const err = await fetchHealth(createTestClient()).catch((e: unknown) => e);
    expect(err).toBeInstanceOf(TimestampOverflowError);
    expect(err).toBeInstanceOf(ApiError);
    if (err instanceof TimestampOverflowError) {
      expect(err.status).toBe(500);
      expect(err.code).toBe('TIMESTAMP_OVERFLOW');
      expect(err.message).toBe('Timestamp overflow');
      expect(err.extra).toBe('Millis exceeded SafeInt bounds');
      expect(err.origin).toBe('SERVER.ROUTE_HANDLER.HEALTH.SAFE_INT_OVERFLOW');
      expect(err.requestId).toBe('req-500-overflow');
      expect(err.repairGuide).toBeNull();
    }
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
