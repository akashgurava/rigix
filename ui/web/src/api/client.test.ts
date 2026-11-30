// @vitest-environment node
import { afterEach, describe, expect, it, vi } from 'vitest';
import { ApiError, createApiClient } from './client';

function getFetchCall(
  fetchMock: ReturnType<typeof vi.fn<typeof fetch>>,
  index = 0,
) {
  const call = fetchMock.mock.calls[index];
  if (!call) {
    throw new Error(`Expected fetch call at index ${index}`);
  }
  const [url, init] = call;
  if (!init) {
    throw new Error(`Expected RequestInit at fetch call index ${index}`);
  }
  return { url: String(url), init };
}

describe('API fetch core (createApiClient)', () => {
  afterEach(() => {
    vi.unstubAllGlobals();
  });

  it('injects mandatory client headers on every request', async () => {
    const fetchMock = vi.fn<typeof fetch>().mockResolvedValue(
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
    const { url, init } = getFetchCall(fetchMock);
    expect(url).toBe('/api/health');
    expect(init.method).toBe('GET');
    const headers = new Headers(init.headers);
    expect(headers.get('x-session-id')).toBe('sess-abc');
    expect(headers.get('x-client-platform')).toBe('web');
    expect(headers.get('x-client-version')).toBe('0.1.0');
    expect(headers.get('x-request-id')).toBeTruthy();
    expect(headers.get('x-idempotency-key')).toBeNull();
  });

  it('forwards optional x-idempotency-key header when provided', async () => {
    const fetchMock = vi.fn<typeof fetch>().mockResolvedValue(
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

    const { init } = getFetchCall(fetchMock);
    const headers = new Headers(init.headers);
    expect(headers.get('x-request-id')).toBeTruthy();
    expect(headers.get('x-idempotency-key')).toBe('idem-456');
  });

  it('joins baseUrl, serializes query params, and sets Content-Type for JSON data', async () => {
    const fetchMock = vi.fn<typeof fetch>().mockResolvedValue(
      new Response(JSON.stringify({ ok: true }), {
        status: 200,
        headers: { 'Content-Type': 'application/json' },
      }),
    );
    vi.stubGlobal('fetch', fetchMock);

    const client = createApiClient({
      baseUrl: 'http://localhost:8977',
      sessionId: 'sess-abc',
      clientPlatform: 'web',
      clientVersion: '0.1.0',
    });

    await client({
      method: 'POST',
      url: '/api/items',
      params: { limit: 10, active: true },
      data: { name: 'test' },
    });

    const { url, init } = getFetchCall(fetchMock);
    expect(url).toBe('http://localhost:8977/api/items?limit=10&active=true');
    expect(init.body).toBe(JSON.stringify({ name: 'test' }));
    expect(new Headers(init.headers).get('content-type')).toBe(
      'application/json',
    );
  });

  it('normalizes 400/500 ErrorBody responses into ApiError', async () => {
    const errorBody = {
      code: 'INVALID_REQUEST_HEADER',
      message: { short: 'Missing x-session-id', extra: null },
      origin: 'router',
      repair_guide: 'Include x-session-id header',
      request_id: 'req-999',
    };
    const fetchMock = vi.fn<typeof fetch>().mockResolvedValue(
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

    await expect(
      client({ method: 'GET', url: '/api/health' }),
    ).rejects.toMatchObject({
      name: 'ApiError',
      status: 400,
      code: 'INVALID_REQUEST_HEADER',
      requestId: 'req-999',
    });
  });

  it('throws ApiError with HTTP_ERROR on non-ErrorBody JSON error responses', async () => {
    const fetchMock = vi.fn<typeof fetch>().mockResolvedValue(
      new Response(JSON.stringify({ unexpected: 'shape' }), {
        status: 500,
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

    await expect(
      client({ method: 'GET', url: '/api/health' }),
    ).rejects.toMatchObject({
      name: 'ApiError',
      status: 500,
      code: 'HTTP_ERROR',
    });
  });

  it('throws ApiError on non-JSON error responses', async () => {
    const fetchMock = vi.fn<typeof fetch>().mockResolvedValue(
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

    await expect(
      client({ method: 'GET', url: '/api/health' }),
    ).rejects.toBeInstanceOf(ApiError);
  });

  it('throws ApiError with NETWORK_ERROR when fetch rejects', async () => {
    const fetchMock = vi
      .fn<typeof fetch>()
      .mockRejectedValue(new TypeError('Failed to fetch'));
    vi.stubGlobal('fetch', fetchMock);

    const client = createApiClient({
      baseUrl: '',
      sessionId: 'sess-abc',
      clientPlatform: 'web',
      clientVersion: '0.1.0',
    });

    await expect(
      client({ method: 'GET', url: '/api/health' }),
    ).rejects.toMatchObject({
      name: 'ApiError',
      status: 0,
      code: 'NETWORK_ERROR',
    });
  });

  it('handles 204 No Content without attempting JSON parse', async () => {
    const fetchMock = vi
      .fn<typeof fetch>()
      .mockResolvedValue(new Response(null, { status: 204 }));
    vi.stubGlobal('fetch', fetchMock);

    const client = createApiClient({
      baseUrl: '',
      sessionId: 'sess-abc',
      clientPlatform: 'web',
      clientVersion: '0.1.0',
    });

    const result = await client({ method: 'DELETE', url: '/api/items/1' });
    expect(result.status).toBe(204);
    expect(result.data).toBe('');
  });

  it('throws ApiError when a 200 response has malformed JSON', async () => {
    const fetchMock = vi.fn<typeof fetch>().mockResolvedValue(
      new Response('{not-valid-json', {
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

    await expect(
      client({ method: 'GET', url: '/api/health' }),
    ).rejects.toBeInstanceOf(ApiError);
  });
});
