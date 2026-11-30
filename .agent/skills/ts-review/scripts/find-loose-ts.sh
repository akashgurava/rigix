#!/usr/bin/env bash
set -euo pipefail

# Find all loose TypeScript constructs (undefined, unknown, ?, ??, as, null)
# in ui/web/src/ excluding generated files.

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../../../.." && pwd)"
TARGET_DIR="${1:-$ROOT_DIR/ui/web/src}"

rg -n \
  --glob '!**/generated/**' \
  --glob '*.ts' \
  --glob '*.tsx' \
  '\b(undefined|unknown|as|null)\b|\?\?|\?:|\?\.|\?' \
  "$TARGET_DIR" \
  | grep -v '^[^:]*:[0-9]*:import ' \
  | grep -vE "^[^:]*:[0-9]*:.*(https?://|/api/[^'\"]*\\?)" || true
