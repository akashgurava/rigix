#!/usr/bin/env bash
set -euo pipefail

# Audit loose Kotlin constructs, escape hatches, and swallowed exceptions
# in ui/android/app/src/main/kotlin/.

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

usage() {
  cat <<EOF
Usage: $0 [target_dir]
Audit loose Kotlin constructs, @Suppress annotations, and catch sites under target_dir
(default: $ROOT_DIR/ui/android/app/src/main/kotlin).
EOF
}

if [[ "${1:-}" == "-h" || "${1:-}" == "--help" ]]; then
  usage
  exit 0
fi

if [[ $# -gt 1 ]]; then
  usage >&2
  exit 2
fi

TARGET_DIR="${1:-$ROOT_DIR/ui/android/app/src/main/kotlin}"
if [[ ! -d "$TARGET_DIR" ]]; then
  echo "Error: target directory not found: $TARGET_DIR" >&2
  exit 2
fi

run_scan() {
  local scope_label="$1"
  local pattern="$2"
  local rg_status=0
  local output=""

  echo "=== $scope_label ==="
  output="$(rg -n --glob '*.kt' -- "$pattern" "$TARGET_DIR")" || rg_status=$?
  if [[ "$rg_status" -eq 2 ]]; then
    exit 2
  fi
  if [[ -n "$output" ]]; then
    printf '%s\n' "$output" \
      | grep -vE '^[^:]*:[0-9]*:[[:space:]]*(//|/\*|\*)' || true
  fi
}

LOOSE_PATTERN='!!|\bas\b[^?]|lateinit\b|GlobalScope\b|\b(println|print)\s*\('
ESCAPE_PATTERN='@Suppress\('
CATCH_PATTERN='\bcatch\s*\('

run_scan "PROD: LOOSE_KOTLIN" "$LOOSE_PATTERN"
run_scan "PROD: SUPPRESSIONS" "$ESCAPE_PATTERN"
run_scan "PROD: CATCH_SITES" "$CATCH_PATTERN"
