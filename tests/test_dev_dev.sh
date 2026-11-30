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

echo "Running RGX-20 ./dev.sh dev test suite..."

test_1_dev_sh_help_shows_dev() {
  local id="1" name="test_dev_sh_help_shows_dev"
  local output
  output=$("$REPO_ROOT/dev.sh" --help 2>&1 || true)
  if echo "$output" | grep -q "dev"; then
    pass "$id $name"
  else
    fail "$id $name" "Usage output does not mention 'dev' subcommand"
  fi
}

test_2_dev_sh_dev_starts_axum_and_vite() {
  local id="2" name="test_dev_sh_dev_starts_axum_and_vite"
  local fake_bin log_file
  fake_bin=$(mktemp -d)
  log_file=$(mktemp)

  cat > "$fake_bin/cargo" <<EOF
#!/usr/bin/env bash
echo "PORT=\${PORT:-} cargo \$*" >> "$log_file"
sleep 5
EOF
  chmod +x "$fake_bin/cargo"

  cat > "$fake_bin/pnpm" <<EOF
#!/usr/bin/env bash
echo "pnpm \$*" >> "$log_file"
sleep 5
EOF
  chmod +x "$fake_bin/pnpm"

  PATH="$fake_bin:$PATH" "$REPO_ROOT/dev.sh" dev >/dev/null 2>&1 &
  local dev_pid=$!

  sleep 1
  kill -TERM "$dev_pid" >/dev/null 2>&1 || true
  wait "$dev_pid" >/dev/null 2>&1 || true

  local logs
  logs=$(cat "$log_file")
  rm -rf "$fake_bin" "$log_file"

  if echo "$logs" | grep -q "PORT=8977 cargo" && echo "$logs" | grep -q -- "--port 8978"; then
    pass "$id $name"
  else
    fail "$id $name" "Expected ./dev.sh dev to start cargo on PORT=8977 and pnpm on --port 8978. Logs: $logs"
  fi
}

test_1_dev_sh_help_shows_dev
test_2_dev_sh_dev_starts_axum_and_vite

echo ""
echo "Results: $PASSED passed, $FAILED failed"
[ $FAILED -eq 0 ]
