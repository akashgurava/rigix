import { client } from './client';
import type { HealthResponse } from './generated/types/HealthResponse';
import { healthResponseSchema } from './generated/zod/healthResponseSchema';

export type { HealthResponse };

/**
 * Fetches server health status from `GET /api/health` and validates the
 * response payload against the Kubb-generated `healthResponseSchema`.
 */
export async function fetchHealth(signal?: AbortSignal): Promise<HealthResponse> {
  const response = await client({
    method: 'GET',
    url: '/api/health',
    signal,
  });

  return healthResponseSchema.parse(response.data);
}
