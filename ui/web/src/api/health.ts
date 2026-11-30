import type { ApiClient } from './client';
import type { HealthResponse } from './generated/types/HealthResponse';
import { healthResponseSchema } from './generated/zod/healthResponseSchema';

/** Fetches and validates the server health status from `GET /api/health`. */
export async function fetchHealth(client: ApiClient): Promise<HealthResponse> {
  const response = await client<HealthResponse>({
    method: 'GET',
    url: '/api/health',
  });
  return healthResponseSchema.parse(response.data);
}
