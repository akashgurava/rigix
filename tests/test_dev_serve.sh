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

echo "Running RGX-21 ./dev.sh serve test suite..."

test_1_dev_sh_help_shows_serve() {
  local id="1" name="test_dev_sh_help_shows_serve"
  local output
  output=$("$REPO_ROOT/dev.sh" --help 2>&1 || true)
  if echo "$output" | grep -qE "^[[:space:]]*serve\b"; then
    pass "$id $name"
  else
    fail "$id $name" "Usage output does not mention 'serve' subcommand"
  fi
}

test_2_dev_sh_serve_builds_and_runs_release_on_8978() {
  local id="2" name="test_dev_sh_serve_builds_and_runs_release_on_8978"
  local fake_bin log_file
  fake_bin=$(mktemp -d)
  log_file=$(mktemp)

  cat > "$fake_bin/pnpm" <<EOF
#!/usr/bin/env bash
echo "pnpm \$*" >> "$log_file"
EOF
  chmod +x "$fake_bin/pnpm"

  cat > "$fake_bin/cargo" <<EOF
#!/usr/bin/env bash
echo "PORT=\${PORT:-} cargo \$*" >> "$log_file"
if [[ "\$*" == *"run"* ]]; then
  sleep 2
fi
EOF
  chmod +x "$fake_bin/cargo"

  PATH="$fake_bin:$PATH" "$REPO_ROOT/dev.sh" serve >/dev/null 2>&1 &
  local serve_pid=$!

  sleep 1
  kill -TERM "$serve_pid" >/dev/null 2>&1 || true
  wait "$serve_pid" >/dev/null 2>&1 || true

  local logs
  logs=$(cat "$log_file")
  rm -rf "$fake_bin" "$log_file"

  if echo "$logs" | grep -q "pnpm --filter web build" && echo "$logs" | grep -q "PORT=8978 cargo .*--release"; then
    pass "$id $name"
  else
    fail "$id $name" "Expected pnpm --filter web build and PORT=8978 cargo ... --release. Logs: $logs"
  fi
}

test_1_dev_sh_help_shows_serve
test_2_dev_sh_serve_builds_and_runs_release_on_8978

echo ""
echo "Results: $PASSED passed, $FAILED failed"
[ $FAILED -eq 0 ]
