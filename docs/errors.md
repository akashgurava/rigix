# Server Error Reference

This document is the canonical repair guide for coded `AppError` responses emitted by `server/`.

---

## `INVALID_REQUEST_HEADER`

- **HTTP Status**: `400 Bad Request`
- **Meaning**: A mandatory client header (`x-session-id`, `x-client-platform`, `x-client-os`, or `x-client-version`) is missing, empty, contains non-ASCII bytes, or has an unrecognized enum value.
- **How to Fix**:
  1. Ensure the client sends `x-session-id`, `x-client-platform`, `x-client-os`, and `x-client-version` on every `/api/*` request.
  2. Verify `x-client-platform` is one of `web`, `android`, `apple`, `cli`, or `docker`.
  3. Verify `x-client-os` is one of `android`, `ios`, `macos`, `windows`, `linux`, or `browser` (clients on iPadOS must send `ios`; literal `ipados` and `unknown` are rejected).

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
- **Meaning**: The millisecond timestamp exceeded `SafeInt` max (`9_007_199_254_740_991` / `2^53 - 1`).
- **How to Fix**:
  1. Check the host or container system clock (`date -u`) for a far-future date.
