#!/usr/bin/env sh
set -eu

# Verify .githooks/commit-msg against accepted and rejected Rigix commit subjects.

usage() {
  cat <<EOF
Usage: $0 [-h|--help]
Run the .githooks/commit-msg fixture suite against accepted and rejected commit messages.
EOF
}

if [ "${1:-}" = "-h" ] || [ "${1:-}" = "--help" ]; then
  usage
  exit 0
fi

if [ $# -gt 0 ]; then
  usage >&2
  exit 2
fi

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
HOOK="$ROOT_DIR/.githooks/commit-msg"
if [ ! -x "$HOOK" ]; then
  echo "Error: missing or non-executable hook: $HOOK" >&2
  exit 2
fi
TMP_FILE="$(mktemp "${TMPDIR:-/tmp}/commit-msg-test.XXXXXX")"
trap 'rm -f "$TMP_FILE"' EXIT

pass_count=0
fail_count=0

assert_accept() {
  msg="$1"
  printf '%s\n' "$msg" >"$TMP_FILE"
  if "$HOOK" "$TMP_FILE" >/dev/null 2>&1; then
    pass_count=$((pass_count + 1))
  else
    echo "FAIL (expected accept): $msg" >&2
    fail_count=$((fail_count + 1))
  fi
}

assert_reject() {
  label="$1"
  msg="$2"
  printf '%s\n' "$msg" >"$TMP_FILE"
  if "$HOOK" "$TMP_FILE" >/dev/null 2>&1; then
    echo "FAIL (expected reject [$label]): $msg" >&2
    fail_count=$((fail_count + 1))
  else
    pass_count=$((pass_count + 1))
  fi
}

# Accepted TDD stage commits
assert_accept "test(RGX-36-S1): add commit-msg hook tests"
assert_accept "feat(RGX-36-S2): enforce commit taxonomy"
assert_accept "fix(RGX-36-S2): handle carriage return in summary"
assert_accept "refactor(RGX-36-S3): simplify regex validation"
assert_accept "fix(RGX-36-S3): address code review findings"
assert_accept "style(RGX-36-S3): format shell script"
assert_accept "chore(RGX-36-S3): update hook diagnostics"

# Accepted exempt lifecycle commits
assert_accept "wip(RGX-36): pause for conversation"
assert_accept "merge(RGX-36): enforce commit taxonomy"
assert_accept "docs(RGX-36): document commit taxonomy"
assert_accept "chore(RGX-36): add hook verification script"
assert_accept "docs(agents): align hydrogen deltas"
assert_accept "chore(ci): update workflow"
assert_accept "docs(deps): note version bump"
assert_accept "chore(repo): clean up unused script"

# Accepted with leading comments and body
assert_accept "$(printf '# comment line\nfeat(RGX-36-S2): valid with body\n\nBody paragraph.')"

# Rejected: empty or comments-only
assert_reject "empty" ""
assert_reject "comments-only" "# only a comment"

# Rejected: >= 70 chars
assert_reject "70-chars" "feat(RGX-36-S2): 12345678901234567890123456789012345678901234567890123"
assert_reject "over-70-chars" "feat(RGX-36-S2): this commit summary line is definitely longer than seventy characters"

# Rejected: missing RGX-<id> or missing stage suffix
assert_reject "missing-scope" "feat: add something"
assert_reject "non-ticket-feat" "feat(agents): add something"
assert_reject "missing-stage-test" "test(RGX-36): add behavioral tests"
assert_reject "missing-stage-feat" "feat(RGX-36): implement feature"

# Rejected: mismatched stage or invalid stage number
assert_reject "feat-on-S1" "feat(RGX-36-S1): wrong stage"
assert_reject "test-on-S2" "test(RGX-36-S2): wrong stage"
assert_reject "refactor-on-S2" "refactor(RGX-36-S2): wrong stage"
assert_reject "docs-on-S1" "docs(RGX-36-S1): invalid stage"
assert_reject "dropped-S0" "feat(RGX-36-S0): dropped stage"
assert_reject "invalid-S4" "feat(RGX-36-S4): invalid stage"

# Rejected: invalid exempt scope or empty summary after colon
assert_reject "invalid-exempt-scope" "docs(random): invalid scope"
assert_reject "wip-without-ticket" "wip(agents): missing ticket"
assert_reject "empty-after-colon" "feat(RGX-36-S2):"
assert_reject "spaces-after-colon" "feat(RGX-36-S2):   "

echo "test-commit-msg: $pass_count passed, $fail_count failed"
[ "$fail_count" -eq 0 ]
