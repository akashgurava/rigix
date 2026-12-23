/**
 * Unit tests for {@link ApiClientProvider} and {@link useApiClient}.
 *
 * @module
 */
import { render } from '@solidjs/web';
import { afterEach, describe, expect, it, vi } from 'vitest';
import * as z from 'zod';
import {
  type ApiClientConfig,
  ApiClientProvider,
  useApiClient,
} from './ApiClientProvider';
import {
  HttpError,
  InvalidJsonError,
  NetworkError,
  ServerApiError,
  UnexpectedThrownError,
} from './error';

import { clientOs } from './generated/types/ClientOs';
import { clientPlatform } from './generated/types/ClientPlatform';

const testConfig: ApiClientConfig = {
  baseUrl: 'https://api.example.com',
  sessionId: 'sess-123',
  clientPlatform: clientPlatform.web,
  clientOs: clientOs.browser,
  clientVersion: '0.1.0',
};

describe('ApiClientProvider', () => {
  afterEach(() => {
    vi.unstubAllGlobals();
  });

  it('throws when useApiClient is called outside ApiClientProvider', () => {
    function Orphan() {
      useApiClient();
      return null;
    }

    const container = document.createElement('div');
    expect(() => render(() => <Orphan />, container)).toThrow(
      /Context has no provider/,
    );
  });

  it('provides an ApiClient that injects mandatory headers and validates responses', async () => {
    const fetchMock = vi.fn().mockResolvedValue(
      new Response(JSON.stringify({ ok: true }), {
        status: 200,
        headers: { 'Content-Type': 'application/json' },
      }),
    );
    vi.stubGlobal('fetch', fetchMock);

    const captured: { current: ReturnType<typeof useApiClient> | null } = {
      current: null,
    };
    function Consumer() {
      captured.current = useApiClient();
      return <span>ready</span>;
    }

    const container = document.createElement('div');
    const dispose = render(
      () => (
        <ApiClientProvider config={testConfig}>
          <Consumer />
        </ApiClientProvider>
      ),
      container,
    );

    try {
      expect(captured.current).not.toBeNull();
      if (captured.current === null) {
        throw new Error('Expected ApiClient');
      }

      const res = await captured.current.request(
        { method: 'GET', url: '/api/ping', params: { verbose: true } },
        z.strictObject({ ok: z.boolean() }),
      );

      expect(res.data).toEqual({ ok: true });
      expect(fetchMock).toHaveBeenCalledTimes(1);
      const [url, init] = fetchMock.mock.calls[0] ?? [];
      expect(url).toBe('https://api.example.com/api/ping?verbose=true');
      const headers = new Headers(init?.headers);
      expect(headers.get('x-session-id')).toBe('sess-123');
      expect(headers.get('x-client-platform')).toBe('web');
      expect(headers.get('x-client-os')).toBe('browser');
      expect(headers.get('x-client-version')).toBe('0.1.0');
    } finally {
      dispose();
    }
  });

  it('normalizes server ErrorBody responses into ServerApiError with extra', async () => {
    const fetchMock = vi.fn().mockResolvedValue(
      new Response(
        JSON.stringify({
          code: 'SYSTEM_TIME_ERROR',
          message: { short: 'Clock error', extra: 'Before UNIX_EPOCH' },
          origin: 'SERVER.HEALTH',
          repair_guide: null,
          request_id: 'req-1',
        }),
        { status: 500, headers: { 'Content-Type': 'application/json' } },
      ),
    );
    vi.stubGlobal('fetch', fetchMock);

    const captured: { current: ReturnType<typeof useApiClient> | null } = {
      current: null,
    };
    function Consumer() {
      captured.current = useApiClient();
      return null;
    }

    const container = document.createElement('div');
    const dispose = render(
      () => (
        <ApiClientProvider config={testConfig}>
          <Consumer />
        </ApiClientProvider>
      ),
      container,
    );

    try {
      if (captured.current === null) {
        throw new Error('Expected ApiClient');
      }
      const err = await captured.current
        .request({ method: 'GET', url: '/api/health' }, z.unknown())
        .catch((e: unknown) => e);

      expect(err).toBeInstanceOf(ServerApiError);
      if (err instanceof ServerApiError) {
        expect(err.status).toBe(500);
        expect(err.code).toBe('SYSTEM_TIME_ERROR');
        expect(err.message).toBe('Clock error');
        expect(err.extra).toBe('Before UNIX_EPOCH');
        expect(err.origin).toBe('SERVER.HEALTH');
        expect(err.requestId).toBe('req-1');
      }
    } finally {
      dispose();
    }
  });

  it('normalizes fetch rejections into NetworkError', async () => {
    vi.stubGlobal(
      'fetch',
      vi.fn().mockRejectedValue(new TypeError('Failed to fetch')),
    );

    const captured: { current: ReturnType<typeof useApiClient> | null } = {
      current: null,
    };
    function Consumer() {
      captured.current = useApiClient();
      return null;
    }

    const container = document.createElement('div');
    const dispose = render(
      () => (
        <ApiClientProvider config={testConfig}>
          <Consumer />
        </ApiClientProvider>
      ),
      container,
    );

    try {
      if (captured.current === null) {
        throw new Error('Expected ApiClient');
      }
      await expect(
        captured.current.request(
          { method: 'GET', url: '/api/health' },
          z.unknown(),
        ),
      ).rejects.toBeInstanceOf(NetworkError);
    } finally {
      dispose();
    }
  });

  it('sets x-idempotency-key and Content-Type for mutating JSON requests', async () => {
    const fetchMock = vi.fn().mockResolvedValue(
      new Response(JSON.stringify({ id: '1' }), {
        status: 201,
        headers: { 'Content-Type': 'application/json' },
      }),
    );
    vi.stubGlobal('fetch', fetchMock);

    const captured: { current: ReturnType<typeof useApiClient> | null } = {
      current: null,
    };
    function Consumer() {
      captured.current = useApiClient();
      return null;
    }

    const container = document.createElement('div');
    const dispose = render(
      () => (
        <ApiClientProvider config={testConfig}>
          <Consumer />
        </ApiClientProvider>
      ),
      container,
    );

    try {
      if (captured.current === null) {
        throw new Error('Expected ApiClient');
      }
      const res = await captured.current.request(
        {
          method: 'POST',
          url: '/api/items',
          data: { name: 'node-1' },
          idempotencyKey: 'idem-123',
        },
        z.strictObject({ id: z.string() }),
      );

      expect(res.data).toEqual({ id: '1' });
      const [, init] = fetchMock.mock.calls[0] ?? [];
      const headers = new Headers(init?.headers);
      expect(headers.get('x-idempotency-key')).toBe('idem-123');
      expect(headers.get('Content-Type')).toBe('application/json');
      expect(init?.body).toBe(JSON.stringify({ name: 'node-1' }));
    } finally {
      dispose();
    }
  });

  it('joins baseUrl with trailing slash and path prefix with url without leading slash', async () => {
    const fetchMock = vi.fn().mockResolvedValue(
      new Response(JSON.stringify({ ok: true }), {
        status: 200,
        headers: { 'Content-Type': 'application/json' },
      }),
    );
    vi.stubGlobal('fetch', fetchMock);

    const captured: { current: ReturnType<typeof useApiClient> | null } = {
      current: null,
    };
    function Consumer() {
      captured.current = useApiClient();
      return null;
    }

    const container = document.createElement('div');
    const dispose = render(
      () => (
        <ApiClientProvider
          config={{ ...testConfig, baseUrl: 'https://api.example.com/v1/' }}
        >
          <Consumer />
        </ApiClientProvider>
      ),
      container,
    );

    try {
      if (captured.current === null) {
        throw new Error('Expected ApiClient');
      }
      await captured.current.request(
        { method: 'GET', url: 'health' },
        z.strictObject({ ok: z.boolean() }),
      );

      const [url] = fetchMock.mock.calls[0] ?? [];
      expect(url).toBe('https://api.example.com/v1/health');
    } finally {
      dispose();
    }
  });

  it('throws HttpError on non-ErrorBody JSON error responses', async () => {
    vi.stubGlobal(
      'fetch',
      vi.fn().mockResolvedValue(
        new Response(JSON.stringify({ error: 'bad gateway' }), {
          status: 502,
          headers: { 'Content-Type': 'application/json' },
        }),
      ),
    );

    const captured: { current: ReturnType<typeof useApiClient> | null } = {
      current: null,
    };
    function Consumer() {
      captured.current = useApiClient();
      return null;
    }

    const container = document.createElement('div');
    const dispose = render(
      () => (
        <ApiClientProvider config={testConfig}>
          <Consumer />
        </ApiClientProvider>
      ),
      container,
    );

    try {
      if (captured.current === null) {
        throw new Error('Expected ApiClient');
      }
      await expect(
        captured.current.request(
          { method: 'GET', url: '/api/health' },
          z.unknown(),
        ),
      ).rejects.toBeInstanceOf(HttpError);
    } finally {
      dispose();
    }
  });

  it('throws HttpError on non-JSON error responses', async () => {
    vi.stubGlobal(
      'fetch',
      vi.fn().mockResolvedValue(new Response('Bad Gateway', { status: 502 })),
    );

    const captured: { current: ReturnType<typeof useApiClient> | null } = {
      current: null,
    };
    function Consumer() {
      captured.current = useApiClient();
      return null;
    }

    const container = document.createElement('div');
    const dispose = render(
      () => (
        <ApiClientProvider config={testConfig}>
          <Consumer />
        </ApiClientProvider>
      ),
      container,
    );

    try {
      if (captured.current === null) {
        throw new Error('Expected ApiClient');
      }
      await expect(
        captured.current.request(
          { method: 'GET', url: '/api/health' },
          z.unknown(),
        ),
      ).rejects.toBeInstanceOf(HttpError);
    } finally {
      dispose();
    }
  });

  it('handles 204 No Content without attempting JSON parse', async () => {
    vi.stubGlobal(
      'fetch',
      vi.fn().mockResolvedValue(new Response(null, { status: 204 })),
    );

    const captured: { current: ReturnType<typeof useApiClient> | null } = {
      current: null,
    };
    function Consumer() {
      captured.current = useApiClient();
      return null;
    }

    const container = document.createElement('div');
    const dispose = render(
      () => (
        <ApiClientProvider config={testConfig}>
          <Consumer />
        </ApiClientProvider>
      ),
      container,
    );

    try {
      if (captured.current === null) {
        throw new Error('Expected ApiClient');
      }
      const res = await captured.current.request(
        { method: 'GET', url: '/api/ping' },
        z.null(),
      );
      expect(res.status).toBe(204);
      expect(res.data).toBeNull();
    } finally {
      dispose();
    }
  });

  it('throws InvalidJsonError when a 200 response has malformed JSON', async () => {
    vi.stubGlobal(
      'fetch',
      vi.fn().mockResolvedValue(
        new Response('{not-json', {
          status: 200,
          headers: { 'Content-Type': 'application/json' },
        }),
      ),
    );

    const captured: { current: ReturnType<typeof useApiClient> | null } = {
      current: null,
    };
    function Consumer() {
      captured.current = useApiClient();
      return null;
    }

    const container = document.createElement('div');
    const dispose = render(
      () => (
        <ApiClientProvider config={testConfig}>
          <Consumer />
        </ApiClientProvider>
      ),
      container,
    );

    try {
      if (captured.current === null) {
        throw new Error('Expected ApiClient');
      }
      await expect(
        captured.current.request(
          { method: 'GET', url: '/api/health' },
          z.unknown(),
        ),
      ).rejects.toBeInstanceOf(InvalidJsonError);
    } finally {
      dispose();
    }
  });

  it('throws ZodError when a 200 response fails Zod schema validation', async () => {
    vi.stubGlobal(
      'fetch',
      vi.fn().mockResolvedValue(
        new Response(JSON.stringify({ ok: 'not-a-boolean' }), {
          status: 200,
          headers: { 'Content-Type': 'application/json' },
        }),
      ),
    );

    const captured: { current: ReturnType<typeof useApiClient> | null } = {
      current: null,
    };
    function Consumer() {
      captured.current = useApiClient();
      return null;
    }

    const container = document.createElement('div');
    const dispose = render(
      () => (
        <ApiClientProvider config={testConfig}>
          <Consumer />
        </ApiClientProvider>
      ),
      container,
    );

    try {
      if (captured.current === null) {
        throw new Error('Expected ApiClient');
      }
      await expect(
        captured.current.request(
          { method: 'GET', url: '/api/ping' },
          z.strictObject({ ok: z.boolean() }),
        ),
      ).rejects.toBeInstanceOf(z.ZodError);
    } finally {
      dispose();
    }
  });

  it('omits Content-Type and body on mutating requests when data is null', async () => {
    const fetchMock = vi
      .fn()
      .mockResolvedValue(new Response(null, { status: 204 }));
    vi.stubGlobal('fetch', fetchMock);

    const captured: { current: ReturnType<typeof useApiClient> | null } = {
      current: null,
    };
    function Consumer() {
      captured.current = useApiClient();
      return null;
    }

    const container = document.createElement('div');
    const dispose = render(
      () => (
        <ApiClientProvider config={testConfig}>
          <Consumer />
        </ApiClientProvider>
      ),
      container,
    );

    try {
      if (captured.current === null) {
        throw new Error('Expected ApiClient');
      }
      await captured.current.request(
        {
          method: 'DELETE',
          url: '/api/items/1',
          data: null,
          idempotencyKey: 'idem-del-1',
        },
        z.null(),
      );

      const [, init] = fetchMock.mock.calls[0] ?? [];
      const headers = new Headers(init?.headers);
      expect(headers.get('x-idempotency-key')).toBe('idem-del-1');
      expect(headers.get('Content-Type')).toBeNull();
      expect(init?.body).toBeUndefined();
    } finally {
      dispose();
    }
  });

  it('handles 205 Reset Content without attempting JSON parse', async () => {
    vi.stubGlobal(
      'fetch',
      vi.fn().mockResolvedValue(new Response(null, { status: 205 })),
    );

    const captured: { current: ReturnType<typeof useApiClient> | null } = {
      current: null,
    };
    function Consumer() {
      captured.current = useApiClient();
      return null;
    }

    const container = document.createElement('div');
    const dispose = render(
      () => (
        <ApiClientProvider config={testConfig}>
          <Consumer />
        </ApiClientProvider>
      ),
      container,
    );

    try {
      if (captured.current === null) {
        throw new Error('Expected ApiClient');
      }
      const res = await captured.current.request(
        { method: 'GET', url: '/api/reset' },
        z.null(),
      );
      expect(res.status).toBe(205);
      expect(res.data).toBeNull();
    } finally {
      dispose();
    }
  });

  it('wraps non-Error fetch rejections in UnexpectedThrownError as NetworkError cause', async () => {
    vi.stubGlobal('fetch', vi.fn().mockRejectedValue('socket closed'));

    const captured: { current: ReturnType<typeof useApiClient> | null } = {
      current: null,
    };
    function Consumer() {
      captured.current = useApiClient();
      return null;
    }

    const container = document.createElement('div');
    const dispose = render(
      () => (
        <ApiClientProvider config={testConfig}>
          <Consumer />
        </ApiClientProvider>
      ),
      container,
    );

    try {
      if (captured.current === null) {
        throw new Error('Expected ApiClient');
      }
      const err = await captured.current
        .request({ method: 'GET', url: '/api/health' }, z.unknown())
        .catch((e: unknown) => e);

      expect(err).toBeInstanceOf(NetworkError);
      if (err instanceof NetworkError) {
        expect(err.status).toBe(0);
        expect(err.code).toBe('NETWORK_ERROR');
        expect(err.cause).toBeInstanceOf(UnexpectedThrownError);
      }
    } finally {
      dispose();
    }
  });
});
