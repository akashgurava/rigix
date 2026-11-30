import { errorBodySchema } from './generated/zod/errorBodySchema';

/** Configuration for creating a Rigix API client. */
export interface ApiClientConfig {
  baseUrl: string;
  sessionId: string;
  clientPlatform: string;
  clientVersion: string;
}

/** Request options accepted by the API client. */
export interface ApiRequestConfig<TData = unknown> {
  method: string;
  url: string;
  params?: Record<string, string | number | boolean | undefined>;
  data?: TData;
  headers?: HeadersInit;
  idempotencyKey?: string;
}

/** Normalized response returned by the API client. */
export interface ApiResponse<TData = unknown> {
  status: number;
  data: TData;
  headers: Headers;
}

/** Error thrown by the API client for network, HTTP, or payload failures. */
export class ApiError extends Error {
  readonly status: number;
  readonly code: string;
  readonly requestId: string | null;
  readonly origin: string | null;
  readonly repairGuide: string | null;

  constructor(options: {
    message: string;
    status: number;
    code: string;
    requestId: string | null;
    origin: string | null;
    repairGuide: string | null;
    cause?: unknown;
  }) {
    super(options.message, { cause: options.cause });
    this.name = 'ApiError';
    this.status = options.status;
    this.code = options.code;
    this.requestId = options.requestId;
    this.origin = options.origin;
    this.repairGuide = options.repairGuide;
  }
}

export type ApiClient = <TResponse = unknown, TData = unknown>(
  config: ApiRequestConfig<TData>,
) => Promise<ApiResponse<TResponse>>;

function buildUrl(
  baseUrl: string,
  path: string,
  params?: Record<string, string | number | boolean | undefined>,
): string {
  const normalizedBase = baseUrl.replace(/\/+$/, '');
  const normalizedPath = path.startsWith('/') ? path : `/${path}`;
  const full = `${normalizedBase}${normalizedPath}`;

  if (!params) {
    return full;
  }

  const search = new URLSearchParams();
  for (const [key, value] of Object.entries(params)) {
    if (value !== undefined) {
      search.set(key, String(value));
    }
  }
  const qs = search.toString();
  return qs ? `${full}?${qs}` : full;
}

/** Creates a typed fetch-based API client with mandatory Rigix headers and error normalization. */
export function createApiClient(clientConfig: ApiClientConfig): ApiClient {
  return async function request<TResponse = unknown, TData = unknown>(
    req: ApiRequestConfig<TData>,
  ): Promise<ApiResponse<TResponse>> {
    const headers = new Headers(req.headers);
    headers.set('x-client-platform', clientConfig.clientPlatform);
    headers.set('x-client-version', clientConfig.clientVersion);
    headers.set('x-session-id', clientConfig.sessionId);
    headers.set('x-request-id', crypto.randomUUID());

    if (req.idempotencyKey) {
      headers.set('x-idempotency-key', req.idempotencyKey);
    }

    let body: string | undefined;
    if (req.data !== undefined) {
      headers.set('content-type', 'application/json');
      body = JSON.stringify(req.data);
    }

    const url = buildUrl(clientConfig.baseUrl, req.url, req.params);

    let response: Response;
    try {
      response = await fetch(url, {
        method: req.method,
        headers,
        body: body ?? null,
      });
    } catch (error) {
      throw new ApiError({
        message:
          error instanceof Error ? error.message : 'Network request failed',
        status: 0,
        code: 'NETWORK_ERROR',
        requestId: null,
        origin: null,
        repairGuide: null,
        cause: error,
      });
    }

    if (response.status === 204) {
      return {
        status: 204,
        data: '' as TResponse,
        headers: response.headers,
      };
    }

    const text = await response.text();
    let parsed: unknown = text;
    if (text.length > 0) {
      try {
        parsed = JSON.parse(text);
      } catch (error) {
        throw new ApiError({
          message: response.ok
            ? 'Invalid JSON in response body'
            : `HTTP ${response.status}: ${text}`,
          status: response.status,
          code: 'HTTP_ERROR',
          requestId: null,
          origin: null,
          repairGuide: null,
          cause: error,
        });
      }
    }

    if (!response.ok) {
      const errorBody = errorBodySchema.safeParse(parsed);
      if (errorBody.success) {
        const eb = errorBody.data;
        throw new ApiError({
          message: eb.message.short,
          status: response.status,
          code: eb.code,
          requestId: eb.request_id,
          origin: eb.origin,
          repairGuide: eb.repair_guide,
        });
      }

      throw new ApiError({
        message: `HTTP ${response.status}`,
        status: response.status,
        code: 'HTTP_ERROR',
        requestId: null,
        origin: null,
        repairGuide: null,
      });
    }

    return {
      status: response.status,
      data: parsed as TResponse,
      headers: response.headers,
    };
  };
}
