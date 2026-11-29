/**
 * @file Reusable HTTP fetch core for Rigix web client.
 * Injects mandatory client headers (`x-session-id`, `x-client-platform`,
 * `x-client-version`) and normalizes backend `ErrorBody` responses into
 * typed `ApiError` instances.
 */

import { errorBodySchema } from './generated/zod/errorBodySchema';

export type RequestConfig<TData = unknown> = {
  url?: string;
  method: 'GET' | 'PUT' | 'PATCH' | 'POST' | 'DELETE';
  params?: Record<string, unknown>;
  data?: TData;
  responseType?: 'arraybuffer' | 'blob' | 'document' | 'json' | 'text' | 'stream';
  signal?: AbortSignal | undefined;
  headers?: HeadersInit;
};

export type ResponseConfig<TData = unknown> = {
  data: TData;
  status: number;
  statusText: string;
  headers: Headers;
};

export interface ApiClientOptions {
  baseUrl?: string;
  sessionId: string;
  clientPlatform: 'web' | 'desktop' | 'ios' | 'android';
  clientVersion: string;
}

/**
 * Normalized error thrown for non-2xx HTTP responses or network failures.
 */
export class ApiError extends Error {
  readonly status: number;
  readonly code: string;
  readonly origin: string | null;
  readonly repairGuide: string | null;
  readonly requestId: string | null;

  constructor(
    message: string,
    options: {
      status: number;
      code: string;
      origin?: string | null;
      repairGuide?: string | null;
      requestId?: string | null;
    },
  ) {
    super(message);
    this.name = 'ApiError';
    this.status = options.status;
    this.code = options.code;
    this.origin = options.origin ?? null;
    this.repairGuide = options.repairGuide ?? null;
    this.requestId = options.requestId ?? null;
  }
}

/**
 * Creates a configured `fetch` client compatible with Kubb's `@kubb/plugin-client`.
 */
export function createApiClient(options: ApiClientOptions) {
  const baseUrl = options.baseUrl ?? '';

  return async function apiClient<TVariables = unknown>(
    config: RequestConfig<TVariables>,
  ): Promise<ResponseConfig<unknown>> {
    const headers = new Headers(config.headers);
    headers.set('x-session-id', options.sessionId);
    headers.set('x-client-platform', options.clientPlatform);
    headers.set('x-client-version', options.clientVersion);

    const url = `${baseUrl}${config.url ?? ''}`;
    let response: Response;
    try {
      const init: RequestInit = {
        method: config.method,
        headers,
      };
      if (config.signal !== undefined) {
        init.signal = config.signal;
      }
      if (config.data !== undefined) {
        init.body = JSON.stringify(config.data);
      }
      response = await fetch(url, init);
    } catch (err) {
      throw new ApiError(err instanceof Error ? err.message : 'Network request failed', {
        status: 0,
        code: 'NETWORK_ERROR',
      });
    }

    const contentType = response.headers.get('content-type') ?? '';
    const isJson = contentType.includes('application/json');

    if (!response.ok) {
      if (isJson) {
        const raw: unknown = await response.json();
        const parsed = errorBodySchema.safeParse(raw);
        if (parsed.success) {
          throw new ApiError(parsed.data.message.short, {
            status: response.status,
            code: parsed.data.code,
            origin: parsed.data.origin,
            repairGuide: parsed.data.repair_guide,
            requestId: parsed.data.request_id,
          });
        }
        throw new ApiError(`HTTP ${response.status}`, {
          status: response.status,
          code: 'HTTP_ERROR',
        });
      }
      const text = await response.text();
      throw new ApiError(text || `HTTP ${response.status}`, {
        status: response.status,
        code: 'HTTP_ERROR',
      });
    }

    const data: unknown = isJson ? await response.json() : await response.text();
    return {
      data,
      status: response.status,
      statusText: response.statusText,
      headers: response.headers,
    };
  };
}

/**
 * Default shared API client instance for `ui/web`.
 */
export const client = createApiClient({
  baseUrl: '',
  sessionId: typeof crypto !== 'undefined' && crypto.randomUUID ? crypto.randomUUID() : 'web-session',
  clientPlatform: 'web',
  clientVersion: '0.1.0',
});

export default client;
