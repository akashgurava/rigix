/**
 * SolidJS Context provider and reactive store for `GET /api/health`.
 *
 * @module
 */
import {
  createContext,
  createEffect,
  createStore,
  type ParentProps,
  useContext,
} from 'solid-js';
import { useApiClient } from './ApiClientProvider';
import {
  NetworkError,
  ServerApiError,
  SystemTimeError,
  TimestampOverflowError,
  UnexpectedThrownError,
} from './error';
import { healthResponseSchema } from './generated/zod/healthResponseSchema';

/** Connectivity and server health state tracked by {@link HealthProvider}. */
export type HealthStatus =
  | 'initializing'
  | 'healthy'
  | 'offline'
  | 'degraded'
  | 'clock_error';

/** Reactive store shape exposed by {@link useHealth}. */
interface MutableHealthState {
  /** Current classified health status of the backend. */
  status: HealthStatus;
  /** Server-reported epoch milliseconds from the last healthy response, or `null`. */
  lastTimestamp: number | null;
  /** Client-local epoch milliseconds when the last check completed, or `null`. */
  lastCheckedAt: number | null;
  /** Most recent normalized error when unhealthy, or `null` when healthy. */
  error: Error | null;
}

/** Reactive store shape exposed by {@link useHealth}. */
export type HealthState = Readonly<MutableHealthState>;

/** Context value returned by {@link useHealth}. */
export interface HealthContextValue {
  /** Reactive health state store. */
  readonly state: HealthState;
  /** Triggers an immediate `/api/health` check and updates {@link state}. */
  readonly checkNow: () => Promise<void>;
}

const DEFAULT_POLL_INTERVAL_MS = 30_000;

const HealthContext = createContext<HealthContextValue>();

/** Props for {@link HealthProvider}. */
export interface HealthProviderProps extends ParentProps {
  /** Polling interval in milliseconds (defaults to `30_000`). */
  readonly pollIntervalMs?: number;
}

function classifyHealthError(error: Error): {
  readonly status: HealthStatus;
  readonly normalized: Error;
} {
  if (error instanceof NetworkError) {
    return { status: 'offline', normalized: error };
  }
  if (error instanceof ServerApiError) {
    const body = {
      code: error.code,
      message: { short: error.message, extra: error.extra },
      origin: error.origin,
      repair_guide: error.repairGuide,
      request_id: error.requestId,
    };
    if (error.code === 'SYSTEM_TIME_ERROR') {
      return {
        status: 'clock_error',
        normalized: new SystemTimeError(error.status, {
          ...body,
          code: 'SYSTEM_TIME_ERROR',
        }),
      };
    }
    if (error.code === 'TIMESTAMP_OVERFLOW') {
      return {
        status: 'clock_error',
        normalized: new TimestampOverflowError(error.status, {
          ...body,
          code: 'TIMESTAMP_OVERFLOW',
        }),
      };
    }
    return { status: 'degraded', normalized: error };
  }
  return {
    status: 'degraded',
    normalized: error,
  };
}

/** Provides reactive `/api/health` state and polling lifecycle to descendants. */
export function HealthProvider(props: HealthProviderProps) {
  const client = useApiClient();
  const [state, setState] = createStore<MutableHealthState>({
    status: 'initializing',
    lastTimestamp: null,
    lastCheckedAt: null,
    error: null,
  });

  const checkNow = async (): Promise<void> => {
    try {
      const response = await client.request(
        { method: 'GET', url: '/api/health' },
        healthResponseSchema,
      );
      setState((s) => {
        s.status = 'healthy';
        s.lastTimestamp = response.data.timestamp;
        s.lastCheckedAt = Date.now();
        s.error = null;
      });
    } catch (error) {
      const caught =
        error instanceof Error
          ? error
          : new UnexpectedThrownError(String(error));
      const { status, normalized } = classifyHealthError(caught);
      setState((s) => {
        s.status = status;
        s.lastCheckedAt = Date.now();
        s.error = normalized;
      });
    }
  };

  createEffect(
    () => props.pollIntervalMs ?? DEFAULT_POLL_INTERVAL_MS,
    (intervalMs) => {
      void checkNow();

      const timerId = window.setInterval(() => {
        void checkNow();
      }, intervalMs);

      const handleOnline = () => {
        void checkNow();
      };
      const handleOffline = () => {
        setState((s) => {
          s.status = 'offline';
          s.lastCheckedAt = Date.now();
        });
      };

      window.addEventListener('online', handleOnline);
      window.addEventListener('offline', handleOffline);

      return () => {
        window.clearInterval(timerId);
        window.removeEventListener('online', handleOnline);
        window.removeEventListener('offline', handleOffline);
      };
    },
  );

  return (
    <HealthContext value={{ state, checkNow }}>{props.children}</HealthContext>
  );
}

/** Retrieve the {@link HealthContextValue} from the nearest {@link HealthProvider}. */
export function useHealth(): HealthContextValue {
  return useContext(HealthContext);
}
