#!/usr/bin/env bash
set -euo pipefail

# Read-only extractor for offloaded Kaneo MCP JSON responses (output.txt or stdin).
# Run without arguments to print usage, TSV columns, and environment variables.

usage() {
  cat <<EOF
Usage: $0 <tasks|search|comments> [file|-]
Output columns (TSV, tabs/newlines collapsed to spaces):
  tasks:    status | <prefix>-number | id | priority | title
  search:   type   | id              | status | title
  comments: id     | createdAt       | user   | content (truncated to 160 chars)
Env: KANEO_TICKET_PREFIX (default: RGX)
EOF
}

if [[ "${1:-}" == "-h" || "${1:-}" == "--help" ]]; then
  usage
  exit 0
fi

if [[ $# -lt 1 || $# -gt 2 ]]; then
  usage >&2
  exit 2
fi

mode="$1"
input="${2:--}"
prefix="${KANEO_TICKET_PREFIX:-RGX}"

case "$mode" in
  tasks|search|comments) ;;
  *)
    echo "Error: unknown mode: $mode" >&2
    usage >&2
    exit 2
    ;;
esac

if ! command -v jq >/dev/null 2>&1; then
  echo "Error: jq is required but not installed." >&2
  exit 1
fi

if [[ "$input" != "-" && ! -r "$input" ]]; then
  echo "Error: cannot read input file: $input" >&2
  exit 2
fi

case "$mode" in
  tasks)
    jq -r --arg prefix "$prefix" '
      (.data.columns // error("expected .data.columns from list_tasks output")) as $cols
      | [
          ($cols[] | (.id // "unknown") as $col | (.tasks // [])[] | . + { _col: $col }),
          ((.data.plannedTasks // [])[] | . + { _col: "planned" }),
          ((.data.archivedTasks // [])[] | . + { _col: "archived" })
        ]
      | sort_by(.number // 0)
      | .[]
      | [
          (.status // ._col),
          (if .number != null then "\($prefix)-\(.number)" else "-" end),
          (.id // "-"),
          (.priority // "-"),
          ((.title // "") | gsub("[\t\r\n]+"; " "))
        ]
      | @tsv
    ' "$input"
    ;;
  search)
    jq -r '
      (.results // error("expected .results from search output"))[]
      | [
          (.type // "-"),
          (.id // "-"),
          (.status // "-"),
          ((.title // "") | gsub("[\t\r\n]+"; " "))
        ]
      | @tsv
    ' "$input"
    ;;
  comments)
    jq -r '
      (if type == "array" then . else error("expected JSON array from list_task_comments output") end)[]
      | [
          (.id // "-"),
          (.createdAt // "-"),
          (.user.name // .userId // "-"),
          ((.content // "") | gsub("[\t\r\n]+"; " ") | .[0:160])
        ]
      | @tsv
    ' "$input"
    ;;
  *)
    echo "Error: unknown mode: $mode" >&2
    usage >&2
    exit 2
    ;;
esac
