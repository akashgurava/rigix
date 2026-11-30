/**
 * Typed health service for `GET /api/health`.
 *
 * @module
 */
import type * as z from 'zod';
import type { ApiClient } from './client';
import {
  ServerApiError,
  SystemTimeError,
  TimestampOverflowError,
} from './error';
import { healthResponseSchema } from './generated/zod/healthResponseSchema';

/** Validated payload returned by `GET /api/health`. */
export type HealthResponse = z.infer<typeof healthResponseSchema>;

/**
 * Fetch the server health status and timestamp via the provided {@link ApiClient}.
 * Maps health-specific server error codes to {@link SystemTimeError} and
 * {@link TimestampOverflowError}.
 */
export async function fetchHealth(client: ApiClient): Promise<HealthResponse> {
  try {
    const response = await client.request(
      {
        method: 'GET',
        url: '/api/health',
      },
      healthResponseSchema,
    );
    return response.data;
  } catch (error) {
    if (error instanceof ServerApiError) {
      const body = {
        code: error.code,
        message: { short: error.message, extra: error.extra },
        origin: error.origin,
        repair_guide: error.repairGuide,
        request_id: error.requestId,
      };
      if (error.code === 'SYSTEM_TIME_ERROR') {
        throw new SystemTimeError(error.status, {
          ...body,
          code: 'SYSTEM_TIME_ERROR',
        });
      }
      if (error.code === 'TIMESTAMP_OVERFLOW') {
        throw new TimestampOverflowError(error.status, {
          ...body,
          code: 'TIMESTAMP_OVERFLOW',
        });
      }
    }
    throw error;
  }
}
