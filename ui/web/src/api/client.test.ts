import { afterEach, describe, expect, it, vi } from 'vitest';
import * as z from 'zod';
import { ApiClient } from './client';

interface FetchCall {
  url: string;
  init: RequestInit;
}

function getFetchCall(
  fetchMock: ReturnType<typeof vi.fn<typeof fetch>>,
  index: number,
): FetchCall {
  const call = fetchMock.mock.calls[index];
  if (!call) {
    throw new Error(`Expected fetch call at index ${index}`);
  }
  const url = call[0];
  const init = call[1];
  if (typeof url !== 'string' || !init) {
    throw new Error(`Expected string URL and RequestInit at index ${index}`);
  }
  return { url, init };
}

function createTestClient(baseUrl = ''): ApiClient {
  return new ApiClient({
    baseUrl,
    sessionId: 'sess-abc',
    clientPlatform: 'web',
    clientVersion: '0.1.0',
  });
}

function stubFetchResponse(
  body: BodyInit | null,
  init: ResponseInit,
): ReturnType<typeof vi.fn<typeof fetch>> {
  const fetchMock = vi
    .fn<typeof fetch>()
    .mockResolvedValue(new Response(body, init));
  vi.stubGlobal('fetch', fetchMock);
  return fetchMock;
}

const UUID_REGEX =
  /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;

const okSchema = z.object({ ok: z.boolean() });
type OkPayload = z.infer<typeof okSchema>;

const itemSchema = z.object({ id: z.number() });
type ItemPayload = z.infer<typeof itemSchema>;

const emptySchema = z.void();
type EmptyPayload = z.infer<typeof emptySchema>;

interface CreateItemBody {
  name: string;
}

describe('API fetch core (ApiClient)', () => {
  afterEach(() => {
    vi.restoreAllMocks();
  });

  it('injects all mandatory client headers including unique UUID x-request-id', async () => {
    const fetchMock = vi.fn<typeof fetch>().mockImplementation(() =>
      Promise.resolve(
        new Response(JSON.stringify({ ok: true }), {
          status: 200,
          headers: { 'Content-Type': 'application/json' },
        }),
      ),
    );
    vi.stubGlobal('fetch', fetchMock);

    const client = createTestClient();

    const res = await client.request<OkPayload, never>(
      { method: 'GET', url: '/api/health' },
      okSchema,
    );
    await client.request<OkPayload, never>(
      { method: 'GET', url: '/api/health' },
      okSchema,
    );

    expect(res.status).toBe(200);
    expect(res.data).toEqual({ ok: true });

    const first = getFetchCall(fetchMock, 0);
    const second = getFetchCall(fetchMock, 1);
    expect(first.url).toBe('/api/health');
    expect(first.init.method).toBe('GET');

    const headers1 = new Headers(first.init.headers);
    const headers2 = new Headers(second.init.headers);
    expect(headers1.get('x-session-id')).toBe('sess-abc');
    expect(headers1.get('x-client-platform')).toBe('web');
    expect(headers1.get('x-client-version')).toBe('0.1.0');

    const reqId1 = headers1.get('x-request-id');
    const reqId2 = headers2.get('x-request-id');
    expect(reqId1).toMatch(UUID_REGEX);
    expect(reqId2).toMatch(UUID_REGEX);
    expect(reqId1).not.toBe(reqId2);
    expect(headers1.get('x-idempotency-key')).toBeNull();
  });

  it('forwards x-idempotency-key when provided', async () => {
    const fetchMock = stubFetchResponse(JSON.stringify({ ok: true }), {
      status: 200,
      headers: { 'Content-Type': 'application/json' },
    });

    const client = createTestClient();

    await client.request<OkPayload, never>(
      {
        method: 'POST',
        url: '/api/items',
        data: null,
        idempotencyKey: 'idem-456',
      },
      okSchema,
    );

    const { init } = getFetchCall(fetchMock, 0);
    const headers = new Headers(init.headers);
    expect(headers.get('x-request-id')).toMatch(UUID_REGEX);
    expect(headers.get('x-idempotency-key')).toBe('idem-456');
    expect(headers.get('x-session-id')).toBe('sess-abc');
  });

  it('joins baseUrl, serializes query params with URL encoding, and sets Content-Type for JSON body', async () => {
    const fetchMock = stubFetchResponse(JSON.stringify({ id: 1 }), {
      status: 201,
      headers: { 'Content-Type': 'application/json' },
    });

    const client = createTestClient('http://localhost:8977/');

    const res = await client.request<ItemPayload, CreateItemBody>(
      {
        method: 'POST',
        url: '/api/items',
        params: { limit: 10, active: true, q: 'hello world' },
        data: { name: 'test' },
        idempotencyKey: 'idem-create-1',
      },
      itemSchema,
    );

    expect(res.status).toBe(201);
    expect(res.data).toEqual({ id: 1 });

    const { url, init } = getFetchCall(fetchMock, 0);
    expect(url).toBe(
      'http://localhost:8977/api/items?limit=10&active=true&q=hello+world',
    );
    expect(init.body).toBe(JSON.stringify({ name: 'test' }));
    expect(new Headers(init.headers).get('content-type')).toBe(
      'application/json',
    );
  });

  it('joins baseUrl without trailing slash, url without leading slash, and path prefix', async () => {
    const fetchMock = stubFetchResponse(JSON.stringify({ ok: true }), {
      status: 200,
      headers: { 'Content-Type': 'application/json' },
    });

    const client = createTestClient('http://localhost:8977/v1');

    await client.request<OkPayload, never>(
      { method: 'GET', url: 'api/health' },
      okSchema,
    );

    const { url } = getFetchCall(fetchMock, 0);
    expect(url).toBe('http://localhost:8977/v1/api/health');
  });

  it('normalizes 400/500 ErrorBody responses into ApiError including extra and repairGuide', async () => {
    const errorPayload = {
      code: 'INVALID_REQUEST_HEADER',
      message: {
        short: 'Missing x-session-id header',
        extra: 'Header x-session-id is required',
      },
      request_id: 'req-999',
      origin: 'SERVER.MW.HEADERS',
      repair_guide: 'Provide x-session-id',
    };

    stubFetchResponse(JSON.stringify(errorPayload), {
      status: 400,
      headers: { 'Content-Type': 'application/json' },
    });

    const client = createTestClient();

    await expect(
      client.request<OkPayload, never>(
        { method: 'GET', url: '/api/health' },
        okSchema,
      ),
    ).rejects.toMatchObject({
      name: 'ServerApiError',
      status: 400,
      code: 'INVALID_REQUEST_HEADER',
      message: 'Missing x-session-id header',
      requestId: 'req-999',
      origin: 'SERVER.MW.HEADERS',
      repairGuide: 'Provide x-session-id',
    });
  });

  it('throws ApiError with HTTP_ERROR on non-ErrorBody JSON error responses', async () => {
    stubFetchResponse(JSON.stringify({ detail: 'unexpected' }), {
      status: 500,
      headers: { 'Content-Type': 'application/json' },
    });

    const client = createTestClient();

    await expect(
      client.request<OkPayload, never>(
        { method: 'GET', url: '/api/health' },
        okSchema,
      ),
    ).rejects.toMatchObject({
      name: 'HttpError',
      status: 500,
      code: 'HTTP_ERROR',
      requestId: null,
      origin: null,
      repairGuide: null,
    });
  });

  it('throws ApiError with status and HTTP_ERROR on non-JSON error responses', async () => {
    stubFetchResponse('Bad Gateway', {
      status: 502,
      headers: { 'Content-Type': 'text/plain' },
    });

    const client = createTestClient();

    await expect(
      client.request<OkPayload, never>(
        { method: 'GET', url: '/api/health' },
        okSchema,
      ),
    ).rejects.toMatchObject({
      name: 'HttpError',
      status: 502,
      code: 'HTTP_ERROR',
      message: 'HTTP 502: Bad Gateway',
      requestId: null,
      origin: null,
      repairGuide: null,
    });
  });

  it('throws ApiError with NETWORK_ERROR when fetch rejects', async () => {
    const fetchMock = vi
      .fn<typeof fetch>()
      .mockRejectedValue(new TypeError('Failed to fetch'));
    vi.stubGlobal('fetch', fetchMock);

    const client = createTestClient();

    await expect(
      client.request<OkPayload, never>(
        { method: 'GET', url: '/api/health' },
        okSchema,
      ),
    ).rejects.toMatchObject({
      name: 'NetworkError',
      status: 0,
      code: 'NETWORK_ERROR',
      requestId: null,
      origin: null,
      repairGuide: null,
    });
  });

  it('handles 204 No Content without attempting JSON parse', async () => {
    stubFetchResponse(null, { status: 204 });

    const client = createTestClient();

    const result = await client.request<EmptyPayload, never>(
      {
        method: 'DELETE',
        url: '/api/items/1',
        data: null,
        idempotencyKey: 'idem-del-1',
      },
      emptySchema,
    );
    expect(result.status).toBe(204);
    expect(result.data).toBeUndefined();
  });

  it('throws ApiError with status and HTTP_ERROR when a 200 response has malformed JSON', async () => {
    stubFetchResponse('{not-valid-json', {
      status: 200,
      headers: { 'content-type': 'application/json' },
    });

    const client = createTestClient();

    await expect(
      client.request<OkPayload, never>(
        { method: 'GET', url: '/api/health' },
        okSchema,
      ),
    ).rejects.toMatchObject({
      name: 'InvalidJsonError',
      status: 200,
      code: 'HTTP_ERROR',
      message: 'Invalid JSON in response body',
    });
  });

  it('throws ZodError when a 200 response fails Zod schema validation', async () => {
    stubFetchResponse(JSON.stringify({ ok: 'not-a-boolean' }), {
      status: 200,
      headers: { 'content-type': 'application/json' },
    });

    const client = createTestClient();

    await expect(
      client.request<OkPayload, never>(
        { method: 'GET', url: '/api/health' },
        okSchema,
      ),
    ).rejects.toBeInstanceOf(z.ZodError);
  });
});
