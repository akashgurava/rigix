# Server Error Reference

This document is the canonical repair guide for coded `AppError` responses emitted by `server/`.

---

## `INVALID_REQUEST_HEADER`

- **HTTP Status**: `400 Bad Request`
- **Meaning**: A mandatory client header (`x-session-id`, `x-client-platform`, or `x-client-version`) is missing, empty, contains non-ASCII bytes, or has an unrecognized `x-client-platform` value (`web | desktop | ios | android | cli`).
- **How to Fix**:
  1. Ensure the client sends `x-session-id`, `x-client-platform`, and `x-client-version` on every request.
  2. Verify `x-client-platform` is one of `web`, `desktop`, `ios`, `android`, or `cli`.

---

## `SYSTEM_TIME_ERROR`

- **HTTP Status**: `500 Internal Server Error`
- **Meaning**: `SystemTime::now().duration_since(UNIX_EPOCH)` returned a `SystemTimeError` because the host system clock is set earlier than `1970-01-01T00:00:00Z`.
- **How to Fix**:
  1. Check the host or container system clock (`date -u`).
  2. Ensure NTP / time synchronization is active on the host machine.
  3. In tests, verify no mocked or shifted `SystemTime` is earlier than `UNIX_EPOCH`.

---

## `TIMESTAMP_OVERFLOW`

- **HTTP Status**: `500 Internal Server Error`
- **Meaning**: The millisecond timestamp exceeded `i64::MAX`.
- **How to Fix**:
  1. Check the host or container system clock (`date -u`) for a far-future date.
