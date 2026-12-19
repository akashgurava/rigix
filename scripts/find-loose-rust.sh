#!/usr/bin/env bash
set -euo pipefail

# Audit lint suppressions and panic/stub hatches in server/src/.

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TARGET_DIR="${1:-$ROOT_DIR/server/src}"

run_scan() {
  local scope_label="$1"
  local pattern="$2"

  echo "=== $scope_label ==="
  rg -n --glob '*.rs' "$pattern" "$TARGET_DIR" \
    | grep -vE '^[^:]*:[0-9]*:[[:space:]]*//' || true
}

ESCAPE_PATTERN='#\[allow\('
HATCH_PATTERN='\b(unwrap|expect)\s*\(|\b(panic|todo|unimplemented|dbg|println|eprintln)!\s*\('

run_scan "PROD: LINT_SUPPRESSIONS" "$ESCAPE_PATTERN"
run_scan "PROD: PANIC_AND_STUB_HATCHES" "$HATCH_PATTERN"
