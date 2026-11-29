export const errorBodyCodeEnum = {
  INVALID_REQUEST_HEADER: 'INVALID_REQUEST_HEADER',
  SYSTEM_TIME_ERROR: 'SYSTEM_TIME_ERROR',
  TIMESTAMP_OVERFLOW: 'TIMESTAMP_OVERFLOW',
} as const;

(typeof errorBodyCodeEnum)[keyof typeof errorBodyCodeEnum]

{
  /**
   * @description Machine-readable error codes emitted in HTTP error responses.
   */
  code: ErrorBodyCodeEnumKey;
  /**
   * @description Human-safe error summary returned inside `ErrorBody`.
   */
  message: ErrorMessage;
  origin?: string | null;
  repair_guide?: string | null;
  request_id?: string | null;
}
