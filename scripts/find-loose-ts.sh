#!/usr/bin/env bash
set -euo pipefail

# Audit loose TypeScript constructs, escape hatches, and throw/catch sites
# in ui/web/src/ excluding generated files, separated into production and tests.

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

usage() {
  cat <<EOF
Usage: $0 [target_dir]
Audit loose TypeScript constructs, escape hatches, and throw/catch sites under target_dir
(default: $ROOT_DIR/ui/web/src), excluding generated files.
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

TARGET_DIR="${1:-$ROOT_DIR/ui/web/src}"
if [[ ! -d "$TARGET_DIR" ]]; then
  echo "Error: target directory not found: $TARGET_DIR" >&2
  exit 2
fi

run_scan() {
  local scope_label="$1"
  local pattern="$2"
  shift 2
  local rg_status=0
  local output=""

  echo "=== $scope_label ==="
  output="$(rg -n \
    --glob '!**/generated/**' \
    "$@" \
    -- \
    "$pattern" \
    "$TARGET_DIR")" || rg_status=$?
  if [[ "$rg_status" -eq 2 ]]; then
    exit 2
  fi
  if [[ -n "$output" ]]; then
    printf '%s\n' "$output" \
      | grep -vE '^[^:]*:[0-9]*:[[:space:]]*(//|/\*|\*)' \
      | grep -v '^[^:]*:[0-9]*:import ' \
      | grep -vE "^[^:]*:[0-9]*:.*(https?://|/api/[^'\"]*\\?)" || true
  fi
}

LOOSE_PATTERN='\bunknown\b|\?\?|\?:|\?\.|\?'
ESCAPE_PATTERN='@ts-ignore|@ts-expect-error|@ts-nocheck|biome-ignore|eslint-disable|\{\s*\}|JSON\.parse\('
ERROR_PATTERN='\bthrow\b|Promise\.reject|\bcatch\s*\('

run_scan "PROD: LOOSE_TYPES" "$LOOSE_PATTERN" --glob '*.ts' --glob '*.tsx' --glob '!*.test.ts' --glob '!*.test.tsx'
run_scan "PROD: ESCAPE_HATCHES" "$ESCAPE_PATTERN" --glob '*.ts' --glob '*.tsx' --glob '!*.test.ts' --glob '!*.test.tsx'
run_scan "PROD: THROWS_AND_CATCHES" "$ERROR_PATTERN" --glob '*.ts' --glob '*.tsx' --glob '!*.test.ts' --glob '!*.test.tsx'
run_scan "TESTS: LOOSE_TYPES" "$LOOSE_PATTERN" --glob '*.test.ts' --glob '*.test.tsx'
