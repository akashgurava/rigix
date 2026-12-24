#!/usr/bin/env bash
set -euo pipefail

# Read-only extractor for offloaded Kaneo MCP JSON responses (output.txt or stdin).
# Usage: scripts/kaneo-extract.sh <tasks|search|comments> [file|-]

usage() {
  echo "Usage: $0 <tasks|search|comments> [file|-]" >&2
  exit 1
}

if [[ $# -lt 1 || $# -gt 2 ]]; then
  usage
fi

mode="$1"
input="${2:--}"

if ! command -v jq >/dev/null 2>&1; then
  echo "Error: jq is required but not installed." >&2
  exit 1
fi

if [[ "$input" != "-" && ! -r "$input" ]]; then
  echo "Error: cannot read input file: $input" >&2
  exit 1
fi

case "$mode" in
  tasks)
    jq -er '
      (.data.columns // error("expected .data.columns from list_tasks output"))
      | [ .[] | (.id // "unknown") as $col | (.tasks // [])[] | . + { _col: $col } ]
      | sort_by(.number // 0)
      | .[]
      | [
          (.status // ._col),
          (if .number != null then "RGX-\(.number)" else "-" end),
          (.id // "-"),
          (.priority // "-"),
          ((.title // "") | gsub("[\t\r\n]+"; " "))
        ]
      | @tsv
    ' "$input"
    ;;
  search)
    jq -er '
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
    jq -er '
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
    usage
    ;;
esac
