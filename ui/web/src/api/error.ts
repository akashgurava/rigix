/**
 * Typed API error hierarchy mirroring the server's structured error model.
 *
 * @module
 */
import type { ErrorBody } from './generated/types/ErrorBody';

/** Wraps a non-`Error` value thrown at runtime so error causes are always typed `Error` instances. */
export class UnexpectedThrownError extends Error {
  /** Stringified representation of the non-`Error` value that was thrown. */
  readonly value: string;

  constructor(value: string) {
    super(`Non-Error value thrown: ${value}`);
    this.name = 'UnexpectedThrownError';
    this.value = value;
  }
}

/** Base error thrown by {@link ApiClient} for network, HTTP, or payload failures. */
export class ApiError extends Error {
  /** HTTP status code, or `0` for transport/network failures. */
  readonly status: number;
  /** Machine-readable error code (e.g., `NETWORK_ERROR`, `HTTP_ERROR`, or server error code). */
  readonly code: string;
  /** Server-assigned request ID for tracing, or `null` when unavailable. */
  readonly requestId: string | null;
  /** Server error origin identifier, or `null` for client-side errors. */
  readonly origin: string | null;
  /** Optional remediation guidance from the server, or `null`. */
  readonly repairGuide: string | null;
  /** Optional extended human-safe message from the server, or `null`. */
  readonly extra: string | null;

  constructor(options: {
    name: string;
    message: string;
    status: number;
    code: string;
    requestId: string | null;
    origin: string | null;
    repairGuide: string | null;
    extra: string | null;
    cause: Error | null;
  }) {
    super(options.message, { cause: options.cause });
    this.name = options.name;
    this.status = options.status;
    this.code = options.code;
    this.requestId = options.requestId;
    this.origin = options.origin;
    this.repairGuide = options.repairGuide;
    this.extra = options.extra;
  }
}

/** Thrown when `fetch` rejects due to a network or transport failure. */
export class NetworkError extends ApiError {
  constructor(cause: Error) {
    super({
      name: 'NetworkError',
      message: cause.message,
      status: 0,
      code: 'NETWORK_ERROR',
      requestId: null,
      origin: null,
      repairGuide: null,
      extra: null,
      cause,
    });
  }
}

/** Thrown when a `2xx` response body cannot be parsed as JSON. */
export class InvalidJsonError extends ApiError {
  constructor(status: number, cause: Error) {
    super({
      name: 'InvalidJsonError',
      message: 'Invalid JSON in response body',
      status,
      code: 'HTTP_ERROR',
      requestId: null,
      origin: null,
      repairGuide: null,
      extra: null,
      cause,
    });
  }
}

/** Thrown when a non-`2xx` response does not match the server's {@link ErrorBody} schema. */
export class HttpError extends ApiError {
  constructor(status: number, message: string, cause: Error | null) {
    super({
      name: 'HttpError',
      message,
      status,
      code: 'HTTP_ERROR',
      requestId: null,
      origin: null,
      repairGuide: null,
      extra: null,
      cause,
    });
  }
}

/** Thrown when the server returns a structured {@link ErrorBody} payload. */
export class ServerApiError extends ApiError {
  constructor(status: number, body: ErrorBody) {
    super({
      name: 'ServerApiError',
      message: body.message.short,
      status,
      code: body.code,
      requestId: body.request_id,
      origin: body.origin,
      repairGuide: body.repair_guide,
      extra: body.message.extra,
      cause: null,
    });
  }
}

/** Thrown when the server reports a `SYSTEM_TIME_ERROR` from `GET /api/health`. */
export class SystemTimeError extends ApiError {
  constructor(status: number, body: ErrorBody) {
    super({
      name: 'SystemTimeError',
      message: body.message.short,
      status,
      code: body.code,
      requestId: body.request_id,
      origin: body.origin,
      repairGuide: body.repair_guide,
      extra: body.message.extra,
      cause: null,
    });
  }
}

/** Thrown when the server reports a `TIMESTAMP_OVERFLOW` from `GET /api/health`. */
export class TimestampOverflowError extends ApiError {
  constructor(status: number, body: ErrorBody) {
    super({
      name: 'TimestampOverflowError',
      message: body.message.short,
      status,
      code: body.code,
      requestId: body.request_id,
      origin: body.origin,
      repairGuide: body.repair_guide,
      extra: body.message.extra,
      cause: null,
    });
  }
}
