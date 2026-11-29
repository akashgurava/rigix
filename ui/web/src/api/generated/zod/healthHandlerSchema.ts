healthResponseSchema.describe('JSON payload returned by `GET /api/health`.')

errorBodySchema.describe('Structured JSON error payload returned by `AppError::into_response`.')

errorBodySchema.describe('Structured JSON error payload returned by `AppError::into_response`.')

healthHandlerStatus200Schema

z.union([healthHandlerStatus400Schema, healthHandlerStatus500Schema])
