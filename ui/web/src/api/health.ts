import { z } from 'zod';
import { client } from './client';

/**
 * Strict runtime schema for `GET /api/health` response.
 * Mirrors `HealthResponse` in `docs/specs/openapi.json` with `.strict()`.
 */
export const HealthResponseSchema = z
  .object({
    status: z.enum(['ok']),
    timestamp: z.number().int(),
  })
  .strict();

export type HealthResponse = z.infer<typeof HealthResponseSchema>;

/**
 * Fetches server health status from `GET /api/health` and validates the
 * response payload against `HealthResponseSchema`.
 */
export async function fetchHealth(signal?: AbortSignal): Promise<HealthResponse> {
  const response = await client<unknown>({
    method: 'GET',
    url: '/api/health',
    signal,
  });

  return HealthResponseSchema.parse(response.data);
}
