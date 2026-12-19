#!/usr/bin/env bash
set -euo pipefail

# Audit loose Kotlin constructs, escape hatches, and swallowed exceptions
# in ui/android/app/src/main/kotlin/.

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TARGET_DIR="${1:-$ROOT_DIR/ui/android/app/src/main/kotlin}"

run_scan() {
  local scope_label="$1"
  local pattern="$2"

  echo "=== $scope_label ==="
  rg -n --glob '*.kt' "$pattern" "$TARGET_DIR" \
    | grep -vE '^[^:]*:[0-9]*:[[:space:]]*(//|/\*|\*)' || true
}

LOOSE_PATTERN='!!|\bas\b[^?]|lateinit\b|GlobalScope\b|\b(println|print)\s*\('
ESCAPE_PATTERN='@Suppress\('
CATCH_PATTERN='\bcatch\s*\('

run_scan "PROD: LOOSE_KOTLIN" "$LOOSE_PATTERN"
run_scan "PROD: SUPPRESSIONS" "$ESCAPE_PATTERN"
run_scan "PROD: CATCH_SITES" "$CATCH_PATTERN"
