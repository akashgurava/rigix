/**
 * Strict, stateful HTTP client for the Rigix web UI.
 *
 * Enforces mandatory client/session/request headers, idempotency keys on
 * mutating requests, typed error normalization, and runtime Zod validation.
 *
 * @module
 */
import type * as z from 'zod';
import {
  ApiError,
  HttpError,
  InvalidJsonError,
  NetworkError,
  ServerApiError,
  UnexpectedThrownError,
} from './error';

export { ApiError };

import { errorBodySchema } from './generated/zod/errorBodySchema';

/** Configuration for instantiating an {@link ApiClient}. */
export interface ApiClientConfig {
  baseUrl: string;
  sessionId: string;
  clientPlatform: string;
  clientVersion: string;
}

/** Query parameter map serialized into URL search params. */
export type QueryParams = Record<string, string | number | boolean>;

/** Request options for safe, read-only HTTP methods. */
export interface ReadRequestConfig {
  method: 'GET' | 'HEAD' | 'OPTIONS';
  url: string;
  params?: QueryParams;
}

/** Request options for mutating HTTP methods requiring an idempotency key. */
export interface MutatingRequestConfig<TData> {
  method: 'POST' | 'PUT' | 'PATCH' | 'DELETE';
  url: string;
  params?: QueryParams;
  data: TData | null;
  idempotencyKey: string;
}

/** Request options accepted by {@link ApiClient.request}. */
export type ApiRequestConfig<TData> =
  | ReadRequestConfig
  | MutatingRequestConfig<TData>;

function isMutatingRequest<TData>(
  req: ApiRequestConfig<TData>,
): req is MutatingRequestConfig<TData> {
  return (
    req.method === 'POST' ||
    req.method === 'PUT' ||
    req.method === 'PATCH' ||
    req.method === 'DELETE'
  );
}

/** Normalized response returned by {@link ApiClient.request}. */
export interface ApiResponse<TResponse> {
  status: number;
  data: TResponse;
  headers: Headers;
}

/**
 * Joins `baseUrl`, `path`, and optional `params` into a request URL.
 * Supports empty `baseUrl` for relative paths.
 */
function buildUrl(
  baseUrl: string,
  path: string,
  params: QueryParams | null,
): string {
  const normalizedBase = baseUrl.replace(/\/+$/, '');
  const normalizedPath = path.startsWith('/') ? path : `/${path}`;
  const full = `${normalizedBase}${normalizedPath}`;

  if (!params) {
    return full;
  }

  const search = new URLSearchParams();
  for (const [key, value] of Object.entries(params)) {
    search.set(key, String(value));
  }
  const qs = search.toString();
  return qs ? `${full}?${qs}` : full;
}

/** Strict, stateful HTTP client with mandatory Rigix headers, error normalization, and Zod validation. */
export class ApiClient {
  readonly baseUrl: string;
  readonly sessionId: string;
  readonly clientPlatform: string;
  readonly clientVersion: string;

  constructor(config: ApiClientConfig) {
    this.baseUrl = config.baseUrl;
    this.sessionId = config.sessionId;
    this.clientPlatform = config.clientPlatform;
    this.clientVersion = config.clientVersion;
  }

  /** Sends an HTTP request and validates the response body against `schema` at runtime. */
  readonly request = async <TResponse, TData>(
    req: ApiRequestConfig<TData>,
    schema: z.ZodType<TResponse>,
  ): Promise<ApiResponse<TResponse>> => {
    const headers = new Headers();
    headers.set('x-client-platform', this.clientPlatform);
    headers.set('x-client-version', this.clientVersion);
    headers.set('x-session-id', this.sessionId);
    headers.set('x-request-id', crypto.randomUUID());

    const requestInit: RequestInit = {
      method: req.method,
      headers,
    };

    if (isMutatingRequest(req)) {
      headers.set('x-idempotency-key', req.idempotencyKey);
      if (req.data !== null) {
        headers.set('content-type', 'application/json');
        requestInit.body = JSON.stringify(req.data);
      }
    }

    const url = buildUrl(this.baseUrl, req.url, req.params ?? null);

    let response: Response;
    try {
      response = await fetch(url, requestInit);
    } catch (error) {
      throw error instanceof Error
        ? new NetworkError(error)
        : new NetworkError(new UnexpectedThrownError(String(error)));
    }

    if (response.status === 204) {
      return {
        status: 204,
        data: schema.parse(undefined),
        headers: response.headers,
      };
    }

    const text = await response.text();
    let parsed: string | object | number | boolean | null = text;
    if (text.length > 0) {
      try {
        parsed = JSON.parse(text);
      } catch (error) {
        const cause =
          error instanceof Error
            ? error
            : new UnexpectedThrownError(String(error));
        if (response.ok) {
          throw new InvalidJsonError(response.status, cause);
        }
        throw new HttpError(
          response.status,
          `HTTP ${response.status}: ${text}`,
          cause,
        );
      }
    }

    if (!response.ok) {
      const errorBody = errorBodySchema.safeParse(parsed);
      if (errorBody.success) {
        throw new ServerApiError(response.status, errorBody.data);
      }

      throw new HttpError(response.status, `HTTP ${response.status}`, null);
    }

    return {
      status: response.status,
      data: schema.parse(parsed),
      headers: response.headers,
    };
  };
}
