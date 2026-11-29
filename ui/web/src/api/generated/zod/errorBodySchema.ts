z.strictObject({
  code: z.enum(['INVALID_REQUEST_HEADER', 'SYSTEM_TIME_ERROR', 'TIMESTAMP_OVERFLOW']).describe('Machine-readable error codes emitted in HTTP error responses.'),
  message: errorMessageSchema.describe('Human-safe error summary returned inside `ErrorBody`.'),
  origin: z.string().nullish(),
  repair_guide: z.string().nullish(),
  request_id: z.string().nullish(),
}).describe('Structured JSON error payload returned by `AppError::into_response`.')
