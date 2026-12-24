#!/usr/bin/env bash
set -uo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$REPO_ROOT" || exit 1
SCRIPT="$REPO_ROOT/scripts/kaneo-extract.sh"

TMPDIR_TEST="$(mktemp -d)" || { echo "Error: mktemp -d failed" >&2; exit 1; }
trap 'rm -rf "$TMPDIR_TEST"' EXIT

PASSED=0
FAILED=0

pass() {
  echo "  ✓ $1"
  PASSED=$((PASSED + 1))
}

fail() {
  echo "  ✗ $1" >&2
  FAILED=$((FAILED + 1))
}

# Run a command expecting exit 0 and exact stdout. Optional STDIN_FILE feeds stdin.
assert_ok() {
  local name="$1" expected="$2"
  shift 2
  local actual rc
  if [[ -n "${STDIN_FILE:-}" ]]; then
    actual="$("$@" <"$STDIN_FILE")"
  else
    actual="$("$@")"
  fi
  rc=$?
  if [[ "$rc" -ne 0 ]]; then
    fail "$name (expected exit 0, got $rc)"
  elif [[ "$expected" != "$actual" ]]; then
    fail "$name"
    echo "    expected: $(printf '%q' "$expected")" >&2
    echo "    actual:   $(printf '%q' "$actual")" >&2
  else
    pass "$name"
  fi
}

# Run a command expecting non-zero exit code and non-empty stderr diagnostic.
assert_fails() {
  local name="$1"
  shift
  local err rc
  err="$("$@" 2>&1 >/dev/null)"
  rc=$?
  if [[ "$rc" -eq 0 ]]; then
    fail "$name (expected non-zero exit, got 0)"
  elif [[ -z "$err" ]]; then
    fail "$name (exited $rc with empty stderr)"
  else
    pass "$name"
  fi
}

echo "Running test_kaneo_extract.sh..."

# 1. tasks mode (file, stdin, explicit '-', custom prefix, numeric sort, fallbacks, whitespace)
cat >"$TMPDIR_TEST/tasks.json" <<'EOF'
{
  "data": {
    "columns": [
      {
        "id": "done",
        "name": "Done",
        "tasks": [
          { "id": "t2", "number": 62, "status": "done", "priority": "medium", "title": "Retro\nLine2" }
        ]
      },
      {
        "id": "to-do",
        "name": "To Do",
        "tasks": [
          { "id": "t1", "number": 25, "status": null, "priority": "high", "title": "Doctor\tCheck" },
          { "id": "t3", "number": null, "status": "to-do", "priority": null, "title": "No number" }
        ]
      },
      {
        "tasks": [
          { "id": "t4", "number": 99, "status": null, "priority": "low", "title": "Missing col id" }
        ]
      }
    ],
    "plannedTasks": [
      { "id": "p1", "number": 57, "status": null, "priority": "medium", "title": "Planned item" }
    ],
    "archivedTasks": [
      { "id": "a1", "number": 6, "status": null, "priority": "high", "title": "Archived item" }
    ]
  },
  "pagination": { "totalPages": 1 }
}
EOF

expected_tasks="$(printf 'to-do\t-\tt3\t-\tNo number\narchived\tRGX-6\ta1\thigh\tArchived item\nto-do\tRGX-25\tt1\thigh\tDoctor Check\nplanned\tRGX-57\tp1\tmedium\tPlanned item\ndone\tRGX-62\tt2\tmedium\tRetro Line2\nunknown\tRGX-99\tt4\tlow\tMissing col id')"
assert_ok "tasks from file" "$expected_tasks" "$SCRIPT" tasks "$TMPDIR_TEST/tasks.json"
STDIN_FILE="$TMPDIR_TEST/tasks.json" assert_ok "tasks from stdin" "$expected_tasks" "$SCRIPT" tasks
STDIN_FILE="$TMPDIR_TEST/tasks.json" assert_ok "tasks from explicit -" "$expected_tasks" "$SCRIPT" tasks -

expected_prefixed="$(printf 'to-do\t-\tt3\t-\tNo number\narchived\tFOO-6\ta1\thigh\tArchived item\nto-do\tFOO-25\tt1\thigh\tDoctor Check\nplanned\tFOO-57\tp1\tmedium\tPlanned item\ndone\tFOO-62\tt2\tmedium\tRetro Line2\nunknown\tFOO-99\tt4\tlow\tMissing col id')"
assert_ok "tasks with KANEO_TICKET_PREFIX=FOO" "$expected_prefixed" env KANEO_TICKET_PREFIX=FOO "$SCRIPT" tasks "$TMPDIR_TEST/tasks.json"

# 2. search mode (file, stdin, omitted status)
cat >"$TMPDIR_TEST/search.json" <<'EOF'
{
  "results": [
    { "type": "task", "id": "s1", "status": "to-do", "title": "Flutter Health" },
    { "type": "comment", "id": "c1", "title": "Comment on RGX-44" }
  ]
}
EOF

expected_search="$(printf 'task\ts1\tto-do\tFlutter Health\ncomment\tc1\t-\tComment on RGX-44')"
assert_ok "search from file" "$expected_search" "$SCRIPT" search "$TMPDIR_TEST/search.json"
STDIN_FILE="$TMPDIR_TEST/search.json" assert_ok "search from stdin" "$expected_search" "$SCRIPT" search

# 3. comments mode (file, stdin, user fallbacks, whitespace, 160-char cap)
long_content="$(printf 'a%.0s' $(seq 1 180))"
expected_long="${long_content:0:160}"
cat >"$TMPDIR_TEST/comments.json" <<EOF
[
  { "id": "cm1", "createdAt": "2026-12-24T17:00:00Z", "user": { "name": "25274" }, "content": "### Assignment\n- line 2\tindented" },
  { "id": "cm2", "createdAt": "2026-12-24T17:01:00Z", "userId": "u2", "content": "plain" },
  { "id": "cm3", "createdAt": "2026-12-24T17:02:00Z", "user": null, "userId": null, "content": "$long_content" }
]
EOF

expected_comments="$(printf 'cm1\t2026-12-24T17:00:00Z\t25274\t### Assignment - line 2 indented\ncm2\t2026-12-24T17:01:00Z\tu2\tplain\ncm3\t2026-12-24T17:02:00Z\t-\t%s' "$expected_long")"
assert_ok "comments from file (incl. 160-char cap)" "$expected_comments" "$SCRIPT" comments "$TMPDIR_TEST/comments.json"
STDIN_FILE="$TMPDIR_TEST/comments.json" assert_ok "comments from stdin" "$expected_comments" "$SCRIPT" comments

# 4. empty valid payloads must exit 0 with empty stdout
printf '{"data":{"columns":[]}}' >"$TMPDIR_TEST/empty_tasks.json"
assert_ok "empty tasks (no columns)" "" "$SCRIPT" tasks "$TMPDIR_TEST/empty_tasks.json"
printf '{"data":{"columns":[{"id":"to-do","tasks":[]}]}}' >"$TMPDIR_TEST/empty_col_tasks.json"
assert_ok "empty tasks (empty column)" "" "$SCRIPT" tasks "$TMPDIR_TEST/empty_col_tasks.json"
printf '{"results":[]}' >"$TMPDIR_TEST/empty_search.json"
assert_ok "empty search" "" "$SCRIPT" search "$TMPDIR_TEST/empty_search.json"
printf '[]' >"$TMPDIR_TEST/empty_comments.json"
assert_ok "empty comments" "" "$SCRIPT" comments "$TMPDIR_TEST/empty_comments.json"

# 5. error paths must exit non-zero with stderr message
printf '{"wrong":true}' >"$TMPDIR_TEST/wrong.json"
printf '{invalid json' >"$TMPDIR_TEST/invalid.json"
assert_fails "missing mode" "$SCRIPT"
assert_fails "unknown mode" "$SCRIPT" badmode
assert_fails "too many args" "$SCRIPT" tasks "$TMPDIR_TEST/tasks.json" extra
assert_fails "missing file" "$SCRIPT" tasks "$TMPDIR_TEST/does-not-exist.json"
assert_fails "invalid json" "$SCRIPT" tasks "$TMPDIR_TEST/invalid.json"
assert_fails "wrong tasks shape" "$SCRIPT" tasks "$TMPDIR_TEST/wrong.json"
assert_fails "wrong search shape" "$SCRIPT" search "$TMPDIR_TEST/wrong.json"
assert_fails "wrong comments shape" "$SCRIPT" comments "$TMPDIR_TEST/wrong.json"

echo "Results: $PASSED passed, $FAILED failed"
[[ "$FAILED" -eq 0 ]]
