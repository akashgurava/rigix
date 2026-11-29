z.strictObject({
  extra: z.string().nullish(),
  short: z.string(),
}).describe('Human-safe error summary returned inside `ErrorBody`.')
