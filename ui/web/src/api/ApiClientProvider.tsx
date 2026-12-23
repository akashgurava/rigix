/**
 * SolidJS Context provider for the strict, stateful {@link ApiClient}.
 *
 * @module
 */
import { createContext, type ParentProps, useContext } from 'solid-js';
import type * as z from 'zod';
import {
  HttpError,
  InvalidJsonError,
  NetworkError,
  ServerApiError,
  UnexpectedThrownError,
} from './error';
import type { ClientOsKey } from './generated/types/ClientOs';
import type { ClientPlatformKey } from './generated/types/ClientPlatform';
import { errorBodySchema } from './generated/zod/errorBodySchema';

/** Configuration for instantiating an {@link ApiClient}. */
export interface ApiClientConfig {
  /** Base URL for API requests (e.g., `""` for same-origin `/api`). */
  readonly baseUrl: string;
  /** Client session identifier sent in `x-session-id`. */
  readonly sessionId: string;
  /** Client platform identifier sent in `x-client-platform`. */
  readonly clientPlatform: ClientPlatformKey;
  /** Host operating system identifier sent in `x-client-os`. */
  readonly clientOs: ClientOsKey;
  /** Client version string sent in `x-client-version`. */
  readonly clientVersion: string;
}

/** Query parameter map serialized into URL search params. */
export type QueryParams = Readonly<Record<string, string | number | boolean>>;

/** Request options for safe, read-only HTTP methods. */
export interface ReadRequestConfig {
  /** Read-only HTTP method. */
  readonly method: 'GET' | 'HEAD' | 'OPTIONS';
  /** Request path relative to {@link ApiClientConfig.baseUrl}. */
  readonly url: string;
  /** Optional query parameters appended to the URL. */
  readonly params?: QueryParams;
}

/** Request options for mutating HTTP methods requiring an idempotency key. */
export interface MutatingRequestConfig<TData> {
  /** Mutating HTTP method. */
  readonly method: 'POST' | 'PUT' | 'PATCH' | 'DELETE';
  /** Request path relative to {@link ApiClientConfig.baseUrl}. */
  readonly url: string;
  /** Optional query parameters appended to the URL. */
  readonly params?: QueryParams;
  /** JSON-serializable request payload, or `null` when empty. */
  readonly data: TData | null;
  /** Client-generated key sent in `x-idempotency-key` for safe retries. */
  readonly idempotencyKey: string;
}

/** Request options accepted by {@link ApiClient.request}. */
export type ApiRequestConfig<TData> =
  | ReadRequestConfig
  | MutatingRequestConfig<TData>;

/** Type guard identifying mutating HTTP requests that carry an idempotency key. */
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

/** Strict HTTP client enforcing mandatory headers, idempotency keys, and Zod validation. */
export class ApiClient {
  private readonly config: ApiClientConfig;

  constructor(config: ApiClientConfig) {
    this.config = config;
  }

  /**
   * Execute an HTTP request and validate the JSON response against `schema`.
   *
   * @throws {NetworkError} When `fetch` rejects due to connectivity or transport failure.
   * @throws {InvalidJsonError} When a 2xx response body is not valid JSON.
   * @throws {ServerApiError} When a non-2xx response matches the server `ErrorBody` schema.
   * @throws {HttpError} When a non-2xx response cannot be parsed as a structured `ErrorBody`.
   * @throws {z.ZodError} When the parsed response fails validation against `schema`.
   */
  async request<TData, TResponse>(
    config: ApiRequestConfig<TData>,
    schema: z.ZodType<TResponse>,
  ): Promise<{ status: number; data: TResponse; headers: Headers }> {
    const base = this.config.baseUrl.replace(/\/+$/, '');
    const path = config.url.startsWith('/') ? config.url : `/${config.url}`;
    const url = new URL(`${base}${path}`);

    if (config.params) {
      for (const [key, value] of Object.entries(config.params)) {
        url.searchParams.set(key, String(value));
      }
    }

    const headers = new Headers({
      'x-session-id': this.config.sessionId,
      'x-client-platform': this.config.clientPlatform,
      'x-client-os': this.config.clientOs,
      'x-client-version': this.config.clientVersion,
    });

    let body: string | null = null;
    if (isMutatingRequest(config)) {
      headers.set('x-idempotency-key', config.idempotencyKey);
      if (config.data !== null) {
        headers.set('Content-Type', 'application/json');
        body = JSON.stringify(config.data);
      }
    }

    let response: Response;
    try {
      response = await fetch(url.toString(), {
        method: config.method,
        headers,
        ...(body !== null ? { body } : {}),
      });
    } catch (error) {
      const cause =
        error instanceof Error
          ? error
          : new UnexpectedThrownError(String(error));
      throw new NetworkError(cause);
    }

    if (response.status === 204 || response.status === 205) {
      return {
        status: response.status,
        data: schema.parse(null),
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
  }
}

const ApiClientContext = createContext<ApiClient>();

/** Props for {@link ApiClientProvider}. */
export interface ApiClientProviderProps extends ParentProps {
  /** Optional configuration used to instantiate a default {@link ApiClient}. */
  readonly config?: ApiClientConfig;
  /** Optional pre-built {@link ApiClient} instance (overrides `config`). */
  readonly client?: ApiClient;
}

/**
 * Provides an {@link ApiClient} instance to descendant components.
 *
 * @throws {Error} When neither `client` nor `config` is supplied.
 */
export function ApiClientProvider(props: ApiClientProviderProps) {
  const client =
    props.client ??
    (() => {
      if (!props.config) {
        throw new Error(
          'ApiClientProvider requires either a `client` or `config` prop.',
        );
      }
      return new ApiClient(props.config);
    })();

  return <ApiClientContext value={client}>{props.children}</ApiClientContext>;
}

/**
 * Retrieve the {@link ApiClient} from the nearest {@link ApiClientProvider}.
 *
 * @throws {Error} When called outside an `<ApiClientProvider>`.
 */
export function useApiClient(): ApiClient {
  const client = useContext(ApiClientContext);
  if (!client) {
    throw new Error('useApiClient must be used within an <ApiClientProvider>.');
  }
  return client;
}
