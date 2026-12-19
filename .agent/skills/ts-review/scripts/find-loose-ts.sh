#!/usr/bin/env bash
set -euo pipefail

# Audit loose TypeScript constructs, escape hatches, and throw/catch sites
# in ui/web/src/ excluding generated files, separated into production and tests.

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../../../.." && pwd)"
TARGET_DIR="${1:-$ROOT_DIR/ui/web/src}"

run_scan() {
  local scope_label="$1"
  local pattern="$2"
  shift 2

  echo "=== $scope_label ==="
  rg -n \
    --glob '!**/generated/**' \
    "$@" \
    "$pattern" \
    "$TARGET_DIR" \
    | grep -vE '^[^:]*:[0-9]*:[[:space:]]*(//|/\*|\*)' \
    | grep -v '^[^:]*:[0-9]*:import ' \
    | grep -vE "^[^:]*:[0-9]*:.*(https?://|/api/[^'\"]*\\?)" || true
}

LOOSE_PATTERN='\b(any|unknown|undefined|as)\b|([A-Za-z0-9_$)\]}])!([^=]|$)|\?\?|\?:|\?\.|\?'
ESCAPE_PATTERN='@ts-ignore|@ts-expect-error|@ts-nocheck|biome-ignore|eslint-disable|\b(Function|Object)\b|\{\s*\}|JSON\.parse\(|Object\.assign\('
ERROR_PATTERN='\bthrow\b|Promise\.reject|\bcatch\s*\('

run_scan "PROD: LOOSE_TYPES" "$LOOSE_PATTERN" --glob '*.ts' --glob '*.tsx' --glob '!*.test.ts' --glob '!*.test.tsx'
run_scan "PROD: ESCAPE_HATCHES" "$ESCAPE_PATTERN" --glob '*.ts' --glob '*.tsx' --glob '!*.test.ts' --glob '!*.test.tsx'
run_scan "PROD: THROWS_AND_CATCHES" "$ERROR_PATTERN" --glob '*.ts' --glob '*.tsx' --glob '!*.test.ts' --glob '!*.test.tsx'
run_scan "TESTS: LOOSE_TYPES" "$LOOSE_PATTERN" --glob '*.test.ts' --glob '*.test.tsx'
