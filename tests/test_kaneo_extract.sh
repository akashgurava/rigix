#!/usr/bin/env bash
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SCRIPT="$REPO_ROOT/scripts/kaneo-extract.sh"

TMPDIR_TEST="$(mktemp -d)"
trap 'rm -rf "$TMPDIR_TEST"' EXIT

pass=0
fail=0

assert_eq() {
  local name="$1" expected="$2" actual="$3"
  if [[ "$expected" == "$actual" ]]; then
    pass=$((pass + 1))
  else
    echo "FAIL: $name" >&2
    echo "  expected: $(printf '%q' "$expected")" >&2
    echo "  actual:   $(printf '%q' "$actual")" >&2
    fail=$((fail + 1))
  fi
}

assert_fails() {
  local name="$1"
  shift
  if "$@" >/dev/null 2>&1; then
    echo "FAIL: $name (expected non-zero exit)" >&2
    fail=$((fail + 1))
  else
    pass=$((pass + 1))
  fi
}

# 1. tasks mode (stdin + numeric sort + status fallback + newline/tab normalization)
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
      }
    ]
  },
  "pagination": { "totalPages": 1 }
}
EOF

expected_tasks="$(printf 'to-do\t-\tt3\t-\tNo number\nto-do\tRGX-25\tt1\thigh\tDoctor Check\ndone\tRGX-62\tt2\tmedium\tRetro Line2')"
assert_eq "tasks from file" "$expected_tasks" "$("$SCRIPT" tasks "$TMPDIR_TEST/tasks.json")"
assert_eq "tasks from stdin" "$expected_tasks" "$("$SCRIPT" tasks <"$TMPDIR_TEST/tasks.json")"

# 2. search mode (file + omitted status/number)
cat >"$TMPDIR_TEST/search.json" <<'EOF'
{
  "results": [
    { "type": "task", "id": "s1", "status": "to-do", "title": "Flutter Health" },
    { "type": "comment", "id": "c1", "title": "Comment on RGX-44" }
  ]
}
EOF

expected_search="$(printf 'task\ts1\tto-do\tFlutter Health\ncomment\tc1\t-\tComment on RGX-44')"
assert_eq "search from file" "$expected_search" "$("$SCRIPT" search "$TMPDIR_TEST/search.json")"

# 3. comments mode (user.name vs userId fallback + whitespace normalization)
cat >"$TMPDIR_TEST/comments.json" <<'EOF'
[
  { "id": "cm1", "createdAt": "2026-12-24T17:00:00Z", "user": { "name": "25274" }, "content": "### Assignment\n- line 2\tindented" },
  { "id": "cm2", "createdAt": "2026-12-24T17:01:00Z", "userId": "u2", "content": "plain" }
]
EOF

expected_comments="$(printf 'cm1\t2026-12-24T17:00:00Z\t25274\t### Assignment - line 2 indented\ncm2\t2026-12-24T17:01:00Z\tu2\tplain')"
assert_eq "comments from file" "$expected_comments" "$("$SCRIPT" comments "$TMPDIR_TEST/comments.json")"

# 4. empty valid payloads succeed cleanly
printf '{"data":{"columns":[]}}' >"$TMPDIR_TEST/empty_tasks.json"
assert_eq "empty tasks" "" "$("$SCRIPT" tasks "$TMPDIR_TEST/empty_tasks.json")"
printf '{"results":[]}' >"$TMPDIR_TEST/empty_search.json"
assert_eq "empty search" "" "$("$SCRIPT" search "$TMPDIR_TEST/empty_search.json")"
printf '[]' >"$TMPDIR_TEST/empty_comments.json"
assert_eq "empty comments" "" "$("$SCRIPT" comments "$TMPDIR_TEST/empty_comments.json")"

# 5. error paths exit non-zero
printf '{"wrong":true}' >"$TMPDIR_TEST/wrong.json"
assert_fails "missing mode" "$SCRIPT"
assert_fails "unknown mode" "$SCRIPT" badmode
assert_fails "too many args" "$SCRIPT" tasks "$TMPDIR_TEST/tasks.json" extra
assert_fails "missing file" "$SCRIPT" tasks "$TMPDIR_TEST/does-not-exist.json"
assert_fails "wrong tasks shape" "$SCRIPT" tasks "$TMPDIR_TEST/wrong.json"
assert_fails "wrong search shape" "$SCRIPT" search "$TMPDIR_TEST/wrong.json"
assert_fails "wrong comments shape" "$SCRIPT" comments "$TMPDIR_TEST/wrong.json"

echo "test_kaneo_extract: $pass passed / $fail failed"
[[ "$fail" -eq 0 ]]
