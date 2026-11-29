z.strictObject({
  status: z.enum(['ok']).describe('Health status value returned by `GET /api/health`.'),
  timestamp: z.coerce.bigint().pipe(z.int64()),
}).describe('JSON payload returned by `GET /api/health`.')
