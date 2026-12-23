/**
 * Unit tests for {@link HealthProvider} and {@link useHealth}.
 *
 * @module
 */
import { render } from '@solidjs/web';
import { afterEach, describe, expect, it, vi } from 'vitest';
import { type ApiClientConfig, ApiClientProvider } from './ApiClientProvider';
import { SystemTimeError, TimestampOverflowError } from './error';
import { clientOs } from './generated/types/ClientOs';
import { clientPlatform } from './generated/types/ClientPlatform';
import { HealthProvider, useHealth } from './HealthProvider';

const testConfig: ApiClientConfig = {
  baseUrl: 'https://api.example.com',
  sessionId: 'sess-123',
  clientPlatform: clientPlatform.web,
  clientOs: clientOs.browser,
  clientVersion: '0.1.0',
};

describe('HealthProvider', () => {
  afterEach(() => {
    vi.unstubAllGlobals();
    vi.useRealTimers();
  });

  it('throws when useHealth is called outside HealthProvider', () => {
    function Orphan() {
      useHealth();
      return null;
    }

    const container = document.createElement('div');
    expect(() => render(() => <Orphan />, container)).toThrow(
      /Context has no provider/,
    );
  });

  it('requests /api/health on mount and sets status to healthy with timestamp', async () => {
    const fetchMock = vi.fn().mockResolvedValue(
      new Response(JSON.stringify({ status: 'ok', timestamp: 1700000000000 }), {
        status: 200,
        headers: { 'Content-Type': 'application/json' },
      }),
    );
    vi.stubGlobal('fetch', fetchMock);

    const captured: { current: ReturnType<typeof useHealth> | null } = {
      current: null,
    };
    function Consumer() {
      captured.current = useHealth();
      return <span>{captured.current.state.status}</span>;
    }

    const container = document.createElement('div');
    const dispose = render(
      () => (
        <ApiClientProvider config={testConfig}>
          <HealthProvider>
            <Consumer />
          </HealthProvider>
        </ApiClientProvider>
      ),
      container,
    );

    try {
      await vi.waitFor(() => {
        expect(captured.current?.state.status).toBe('healthy');
      });
      expect(captured.current?.state.lastTimestamp).toBe(1700000000000);
      expect(captured.current?.state.error).toBeNull();
      expect(fetchMock).toHaveBeenCalledTimes(1);
    } finally {
      dispose();
    }
  });

  it('sets clock_error with SystemTimeError when server returns SYSTEM_TIME_ERROR', async () => {
    vi.stubGlobal(
      'fetch',
      vi.fn().mockResolvedValue(
        new Response(
          JSON.stringify({
            code: 'SYSTEM_TIME_ERROR',
            message: { short: 'Clock error', extra: 'Before UNIX_EPOCH' },
            origin: 'SERVER.ROUTE_HANDLER.HEALTH.SYS_TIME',
            repair_guide: null,
            request_id: 'req-500-time',
          }),
          { status: 500, headers: { 'Content-Type': 'application/json' } },
        ),
      ),
    );

    const captured: { current: ReturnType<typeof useHealth> | null } = {
      current: null,
    };
    function Consumer() {
      captured.current = useHealth();
      return null;
    }

    const container = document.createElement('div');
    const dispose = render(
      () => (
        <ApiClientProvider config={testConfig}>
          <HealthProvider>
            <Consumer />
          </HealthProvider>
        </ApiClientProvider>
      ),
      container,
    );

    try {
      await vi.waitFor(() => {
        expect(captured.current?.state.status).toBe('clock_error');
      });
      expect(captured.current?.state.error).toBeInstanceOf(SystemTimeError);
    } finally {
      dispose();
    }
  });

  it('sets clock_error with TimestampOverflowError when server returns TIMESTAMP_OVERFLOW', async () => {
    vi.stubGlobal(
      'fetch',
      vi.fn().mockResolvedValue(
        new Response(
          JSON.stringify({
            code: 'TIMESTAMP_OVERFLOW',
            message: { short: 'Overflow', extra: 'Exceeded SafeInt' },
            origin: 'SERVER.ROUTE_HANDLER.HEALTH.SAFE_INT_OVERFLOW',
            repair_guide: null,
            request_id: 'req-500-overflow',
          }),
          { status: 500, headers: { 'Content-Type': 'application/json' } },
        ),
      ),
    );

    const captured: { current: ReturnType<typeof useHealth> | null } = {
      current: null,
    };
    function Consumer() {
      captured.current = useHealth();
      return null;
    }

    const container = document.createElement('div');
    const dispose = render(
      () => (
        <ApiClientProvider config={testConfig}>
          <HealthProvider>
            <Consumer />
          </HealthProvider>
        </ApiClientProvider>
      ),
      container,
    );

    try {
      await vi.waitFor(() => {
        expect(captured.current?.state.status).toBe('clock_error');
      });
      expect(captured.current?.state.error).toBeInstanceOf(
        TimestampOverflowError,
      );
    } finally {
      dispose();
    }
  });

  it('sets status to offline when fetch rejects with NetworkError', async () => {
    vi.stubGlobal(
      'fetch',
      vi.fn().mockRejectedValue(new TypeError('Failed to fetch')),
    );

    const captured: { current: ReturnType<typeof useHealth> | null } = {
      current: null,
    };
    function Consumer() {
      captured.current = useHealth();
      return null;
    }

    const container = document.createElement('div');
    const dispose = render(
      () => (
        <ApiClientProvider config={testConfig}>
          <HealthProvider>
            <Consumer />
          </HealthProvider>
        </ApiClientProvider>
      ),
      container,
    );

    try {
      await vi.waitFor(() => {
        expect(captured.current?.state.status).toBe('offline');
      });
      expect(captured.current?.state.error).not.toBeNull();
    } finally {
      dispose();
    }
  });

  it('sets status to degraded when 200 response has unknown extra keys', async () => {
    vi.stubGlobal(
      'fetch',
      vi.fn().mockResolvedValue(
        new Response(
          JSON.stringify({
            status: 'ok',
            timestamp: 1700000000000,
            extra: 'unexpected',
          }),
          { status: 200, headers: { 'Content-Type': 'application/json' } },
        ),
      ),
    );

    const captured: { current: ReturnType<typeof useHealth> | null } = {
      current: null,
    };
    function Consumer() {
      captured.current = useHealth();
      return null;
    }

    const container = document.createElement('div');
    const dispose = render(
      () => (
        <ApiClientProvider config={testConfig}>
          <HealthProvider>
            <Consumer />
          </HealthProvider>
        </ApiClientProvider>
      ),
      container,
    );

    try {
      await vi.waitFor(() => {
        expect(captured.current?.state.status).toBe('degraded');
      });
      expect(captured.current?.state.error).not.toBeNull();
    } finally {
      dispose();
    }
  });

  it('sets status to degraded when 200 response has invalid status or non-integer timestamp', async () => {
    vi.stubGlobal(
      'fetch',
      vi
        .fn()
        .mockResolvedValue(
          new Response(
            JSON.stringify({ status: 'degraded', timestamp: 123.45 }),
            { status: 200, headers: { 'Content-Type': 'application/json' } },
          ),
        ),
    );

    const captured: { current: ReturnType<typeof useHealth> | null } = {
      current: null,
    };
    function Consumer() {
      captured.current = useHealth();
      return null;
    }

    const container = document.createElement('div');
    const dispose = render(
      () => (
        <ApiClientProvider config={testConfig}>
          <HealthProvider>
            <Consumer />
          </HealthProvider>
        </ApiClientProvider>
      ),
      container,
    );

    try {
      await vi.waitFor(() => {
        expect(captured.current?.state.status).toBe('degraded');
      });
      expect(captured.current?.state.error).not.toBeNull();
    } finally {
      dispose();
    }
  });

  it('polls on interval and stops polling on dispose', async () => {
    vi.useFakeTimers();
    const fetchMock = vi.fn().mockResolvedValue(
      new Response(JSON.stringify({ status: 'ok', timestamp: 1700000000000 }), {
        status: 200,
        headers: { 'Content-Type': 'application/json' },
      }),
    );
    vi.stubGlobal('fetch', fetchMock);

    const container = document.createElement('div');
    const dispose = render(
      () => (
        <ApiClientProvider config={testConfig}>
          <HealthProvider pollIntervalMs={5000}>{null}</HealthProvider>
        </ApiClientProvider>
      ),
      container,
    );

    await vi.advanceTimersByTimeAsync(0);
    expect(fetchMock).toHaveBeenCalledTimes(1);

    await vi.advanceTimersByTimeAsync(5000);
    expect(fetchMock).toHaveBeenCalledTimes(2);

    dispose();
    await vi.advanceTimersByTimeAsync(10000);
    expect(fetchMock).toHaveBeenCalledTimes(2);
  });
});
