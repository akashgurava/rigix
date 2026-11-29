// @vitest-environment node
import { afterEach, describe, expect, it, vi } from 'vitest';
import { ApiError, createApiClient } from './client';

function getFetchCall(fetchMock: ReturnType<typeof vi.fn>, index = 0) {
  const call = fetchMock.mock.calls[index];
  if (!call) {
    throw new Error(`Expected fetch call at index ${index}`);
  }
  return call;
}

describe('API fetch core (createApiClient)', () => {
  afterEach(() => {
    vi.unstubAllGlobals();
  });

  it('injects mandatory client headers on every request', async () => {
    const fetchMock = vi.fn().mockResolvedValue(
      new Response(JSON.stringify({ status: 'ok', timestamp: 1700000000000 }), {
        status: 200,
        headers: { 'Content-Type': 'application/json' },
      }),
    );
    vi.stubGlobal('fetch', fetchMock);

    const client = createApiClient({
      baseUrl: '',
      sessionId: 'sess-abc',
      clientPlatform: 'web',
      clientVersion: '0.1.0',
    });

    await client({ method: 'GET', url: '/api/health' });

    expect(fetchMock).toHaveBeenCalledTimes(1);
    const [, init] = getFetchCall(fetchMock);
    const headers = new Headers(init?.headers);
    expect(headers.get('x-session-id')).toBe('sess-abc');
    expect(headers.get('x-client-platform')).toBe('web');
    expect(headers.get('x-client-version')).toBe('0.1.0');
  });

  it('forwards optional x-request-id and x-idempotency-key headers when provided', async () => {
    const fetchMock = vi.fn().mockResolvedValue(
      new Response(JSON.stringify({ ok: true }), {
        status: 200,
        headers: { 'Content-Type': 'application/json' },
      }),
    );
    vi.stubGlobal('fetch', fetchMock);

    const client = createApiClient({
      baseUrl: '',
      sessionId: 'sess-abc',
      clientPlatform: 'web',
      clientVersion: '0.1.0',
    });

    await client({
      method: 'POST',
      url: '/api/health',
      headers: {
        'x-request-id': 'req-123',
        'x-idempotency-key': 'idem-456',
      },
    });

    const [, init] = getFetchCall(fetchMock);
    const headers = new Headers(init?.headers);
    expect(headers.get('x-request-id')).toBe('req-123');
    expect(headers.get('x-idempotency-key')).toBe('idem-456');
  });

  it('normalizes 400/500 ErrorBody responses into ApiError', async () => {
    const errorBody = {
      code: 'INVALID_REQUEST_HEADER',
      message: { short: 'Missing x-session-id', extra: null },
      origin: 'router',
      repair_guide: 'Include x-session-id header',
      request_id: 'req-999',
    };
    const fetchMock = vi.fn().mockResolvedValue(
      new Response(JSON.stringify(errorBody), {
        status: 400,
        headers: { 'Content-Type': 'application/json' },
      }),
    );
    vi.stubGlobal('fetch', fetchMock);

    const client = createApiClient({
      baseUrl: '',
      sessionId: 'sess-abc',
      clientPlatform: 'web',
      clientVersion: '0.1.0',
    });

    await expect(client({ method: 'GET', url: '/api/health' })).rejects.toMatchObject({
      name: 'ApiError',
      status: 400,
      code: 'INVALID_REQUEST_HEADER',
      requestId: 'req-999',
    });
  });

  it('throws ApiError on non-JSON error responses', async () => {
    const fetchMock = vi.fn().mockResolvedValue(
      new Response('Bad Gateway', {
        status: 502,
        headers: { 'Content-Type': 'text/plain' },
      }),
    );
    vi.stubGlobal('fetch', fetchMock);

    const client = createApiClient({
      baseUrl: '',
      sessionId: 'sess-abc',
      clientPlatform: 'web',
      clientVersion: '0.1.0',
    });

    await expect(client({ method: 'GET', url: '/api/health' })).rejects.toBeInstanceOf(ApiError);
  });
});
