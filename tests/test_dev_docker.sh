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

echo "Running RGX-22 Multi-Stage Dockerfile, Compose & ./dev.sh docker test suite..."

# 1. Multi-stage Dockerfile
test_1_1_dockerfile_multistage_defined() {
  local id="1.1" name="test_dockerfile_multistage_defined"
  if [ ! -f "$REPO_ROOT/Dockerfile" ]; then
    fail "$id $name" "Dockerfile missing at repo root"
    return
  fi

  local from_count
  from_count=$(grep -cE "^FROM " "$REPO_ROOT/Dockerfile" || true)
  if [ "$from_count" -lt 3 ]; then
    fail "$id $name" "Expected at least 3 FROM stages in Dockerfile, found $from_count"
    return
  fi

  if ! grep -q "ui/web" "$REPO_ROOT/Dockerfile" && ! grep -q "pnpm" "$REPO_ROOT/Dockerfile"; then
    fail "$id $name" "Dockerfile does not appear to build ui/web static assets"
    return
  fi

  if ! grep -q "cargo" "$REPO_ROOT/Dockerfile"; then
    fail "$id $name" "Dockerfile does not appear to build server binary via cargo"
    return
  fi

  pass "$id $name"
}

# 2. docker-compose.yml maps port 8978 and has healthcheck
test_1_2_docker_compose_maps_8978_and_healthcheck() {
  local id="1.2" name="test_docker_compose_maps_8978_and_healthcheck"
  if [ ! -f "$REPO_ROOT/docker-compose.yml" ]; then
    fail "$id $name" "docker-compose.yml missing at repo root"
    return
  fi

  if ! grep -q "8978:" "$REPO_ROOT/docker-compose.yml"; then
    fail "$id $name" "docker-compose.yml does not map host port 8978"
    return
  fi

  if ! grep -q "healthcheck:" "$REPO_ROOT/docker-compose.yml" || ! grep -qE "/api/health|healthcheck\.sh" "$REPO_ROOT/docker-compose.yml"; then
    fail "$id $name" "docker-compose.yml does not define a healthcheck against /api/health"
    return
  fi

  pass "$id $name"
}

# 3. ./dev.sh --help lists docker
test_2_1_dev_sh_help_shows_docker() {
  local id="2.1" name="test_dev_sh_help_shows_docker"
  if [ ! -x "$REPO_ROOT/dev.sh" ]; then
    fail "$id $name" "./dev.sh executable missing"
    return
  fi

  local output
  output=$("$REPO_ROOT/dev.sh" --help 2>&1 || true)
  if echo "$output" | grep -q "docker"; then
    pass "$id $name"
  else
    fail "$id $name" "Usage output does not mention 'docker' subcommand"
  fi
}

# 4. ./dev.sh docker builds, launches, and passes healthcheck
test_2_2_dev_sh_docker_builds_and_healthchecks() {
  local id="2.2" name="test_dev_sh_docker_builds_and_healthchecks"
  if [ ! -x "$REPO_ROOT/dev.sh" ]; then
    fail "$id $name" "./dev.sh executable missing"
    return
  fi

  if ! command -v docker >/dev/null 2>&1; then
    fail "$id $name" "docker command not found"
    return
  fi

  # Ensure clean slate
  docker compose down >/dev/null 2>&1 || true

  local exit_code=0
  "$REPO_ROOT/dev.sh" docker >/dev/null 2>&1 || exit_code=$?
  if [ $exit_code -ne 0 ]; then
    docker compose down >/dev/null 2>&1 || true
    fail "$id $name" "./dev.sh docker exited with $exit_code"
    return
  fi

  local status=""
  local session_id
  session_id=$(uuidgen 2>/dev/null || openssl rand -hex 16)
  for _ in $(seq 1 30); do
    status=$(curl -4 -s -o /dev/null -w "%{http_code}" -H "x-session-id: $session_id" -H "x-client-platform: docker" -H "x-client-os: linux" -H "x-client-version: 0.1.0" http://localhost:8978/api/health 2>/dev/null || true)
    if [ "$status" = "200" ]; then
      break
    fi
    sleep 1
  done

  docker compose down >/dev/null 2>&1 || true

  if [ "$status" = "200" ]; then
    pass "$id $name"
  else
    fail "$id $name" "Expected HTTP 200 from http://localhost:8978/api/health, got '$status'"
  fi
}

test_1_1_dockerfile_multistage_defined
test_1_2_docker_compose_maps_8978_and_healthcheck
test_2_1_dev_sh_help_shows_docker
test_2_2_dev_sh_docker_builds_and_healthchecks

echo "Test Results: $PASSED passed, $FAILED failed"
if [ $FAILED -gt 0 ]; then
  exit 1
fi
exit 0
