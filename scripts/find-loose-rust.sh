#!/usr/bin/env bash
set -euo pipefail

# Audit lint suppressions and panic/stub hatches in server/src/,
# splitting inline #[cfg(test)] items out of PROD results.

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

usage() {
  cat <<EOF
Usage: $0 [target_dir]
Audit Rust lint suppressions (#[allow(...)]) and panic/stub hatches under target_dir
(default: $ROOT_DIR/server/src), separating inline #[cfg(test)] blocks into TESTS.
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

TARGET_DIR="${1:-$ROOT_DIR/server/src}"
if [[ ! -d "$TARGET_DIR" ]]; then
  echo "Error: target directory not found: $TARGET_DIR" >&2
  exit 2
fi

rg_matches() {
  local pattern="$1"
  local rg_status=0
  local output=""

  output="$(rg -n --glob '*.rs' -- "$pattern" "$TARGET_DIR")" || rg_status=$?
  if [[ "$rg_status" -eq 2 ]]; then
    exit 2
  fi
  if [[ -n "$output" ]]; then
    printf '%s\n' "$output" | grep -vE '^[^:]*:[0-9]*:[[:space:]]*//' || true
  fi
}

ESCAPE_PATTERN='#\[allow\('
HATCH_PATTERN='\b(unwrap|expect)\s*\(|\b(panic|todo|unimplemented|dbg|println|eprintln)!\s*\('

escape_hits="$(rg_matches "$ESCAPE_PATTERN")"
hatch_hits="$(rg_matches "$HATCH_PATTERN")"

python3 - "$escape_hits" "$hatch_hits" <<'PY'
import re
import sys

escape_raw, hatch_raw = sys.argv[1], sys.argv[2]
cfg_test_re = re.compile(r"^\s*#\[cfg\(test\)\]")
test_lines_cache: dict[str, set[int]] = {}


def compute_test_lines(path: str) -> set[int]:
    if path in test_lines_cache:
        return test_lines_cache[path]
    with open(path, encoding="utf-8") as f:
        lines = f.read().splitlines()
    test_lines: set[int] = set()
    pending_test_attr = False
    in_test_block = False
    block_depth = 0
    saw_open_brace = False
    in_block_comment = False

    for idx, line in enumerate(lines, start=1):
        if cfg_test_re.match(line):
            pending_test_attr = True
            test_lines.add(idx)
            continue

        if in_test_block:
            test_lines.add(idx)
        elif pending_test_attr:
            test_lines.add(idx)
            stripped = line.strip()
            if stripped and not stripped.startswith("#[") and not stripped.startswith("//"):
                in_test_block = True
                pending_test_attr = False
                saw_open_brace = False
                block_depth = 0

        if not in_test_block:
            continue

        i = 0
        in_str = False
        escaped = False
        while i < len(line):
            ch = line[i]
            nxt = line[i + 1] if i + 1 < len(line) else ""
            if in_block_comment:
                if ch == "*" and nxt == "/":
                    in_block_comment = False
                    i += 2
                    continue
                i += 1
                continue
            if in_str:
                if escaped:
                    escaped = False
                elif ch == "\\":
                    escaped = True
                elif ch == "\"":
                    in_str = False
                i += 1
                continue
            if ch == "/" and nxt == "/":
                break
            if ch == "/" and nxt == "*":
                in_block_comment = True
                i += 2
                continue
            if ch == "\"":
                in_str = True
                i += 1
                continue
            if ch == "{":
                saw_open_brace = True
                block_depth += 1
            elif ch == "}":
                block_depth -= 1
                if saw_open_brace and block_depth <= 0:
                    in_test_block = False
                    break
            elif ch == ";" and not saw_open_brace:
                in_test_block = False
                break
            i += 1

    test_lines_cache[path] = test_lines
    return test_lines


def filter_hits(raw_block: str, want_test: bool) -> list[str]:
    out: list[str] = []
    for raw in raw_block.splitlines():
        if not raw:
            continue
        parts = raw.split(":", 2)
        if len(parts) < 3:
            continue
        path, lineno_str, _ = parts
        is_test = int(lineno_str) in compute_test_lines(path)
        if is_test == want_test:
            out.append(raw)
    return out


print("=== PROD: LINT_SUPPRESSIONS ===")
for hit in filter_hits(escape_raw, want_test=False):
    print(hit)

print("=== PROD: PANIC_AND_STUB_HATCHES ===")
for hit in filter_hits(hatch_raw, want_test=False):
    print(hit)

print("=== TESTS: PANIC_AND_STUB_HATCHES ===")
for hit in filter_hits(hatch_raw, want_test=True):
    print(hit)
PY
