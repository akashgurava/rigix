#!/usr/bin/env bash
set -uo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$REPO_ROOT"

PASSED=0
FAILED=0

pass() {
  echo "  ✓ $1"
  PASSED=$((PASSED + 1))
}

fail() {
  echo "  ✗ $1: $2"
  FAILED=$((FAILED + 1))
}

echo "Running RGX-25 Apple Toolchain & ./dev.sh doctor apple test suite..."

test_apple_doctor_checks_prerequisites() {
  local id="1.1" name="test_apple_doctor_checks_prerequisites"
  local output exit_code=0
  output=$("$REPO_ROOT/dev.sh" doctor apple 2>&1) || exit_code=$?
  if [ $exit_code -ne 0 ]; then
    fail "$id $name" "Expected exit code 0, got $exit_code. Output: $output"
    return
  fi
  for item in "xcode-select" "swift"; do
    if ! echo "$output" | grep -qi "$item"; then
      fail "$id $name" "Doctor apple output does not mention '$item'"
      return
    fi
  done
  if ! echo "$output" | grep -qE "✓|✔|\[ok\]|\[OK\]"; then
    fail "$id $name" "Doctor apple output lacks status symbols (checkmarks)"
    return
  fi
  pass "$id $name"
}

test_apple_doctor_missing_tool_fails() {
  local id="1.2" name="test_apple_doctor_missing_tool_fails"
  local fake_bin
  fake_bin=$(mktemp -d)
  local output exit_code=0
  output=$(PATH="$fake_bin:/bin" "$REPO_ROOT/dev.sh" doctor apple 2>&1) || exit_code=$?
  rm -rf "$fake_bin"
  if [ $exit_code -eq 0 ]; then
    fail "$id $name" "Expected non-zero exit code when Apple tools are missing from PATH"
    return
  fi
  if ! echo "$output" | grep -qE "✗|✘|\[fail\]|\[FAIL\]|missing|not found"; then
    fail "$id $name" "Doctor apple output lacks failure indicator when tools are missing"
    return
  fi
  pass "$id $name"
}

test_apple_doctor_checks_prerequisites
test_apple_doctor_missing_tool_fails

echo "Test Results: $PASSED passed, $FAILED failed"
if [ $FAILED -gt 0 ]; then
  exit 1
fi
exit 0
