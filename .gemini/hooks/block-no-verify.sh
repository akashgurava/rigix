#!/usr/bin/env bash
set -euo pipefail

input="$(cat)"
if printf '%s' "$input" | grep -qiE 'git\b[^;&|\n]*--no-verify'; then
  echo "Blocked: 'git --no-verify' is forbidden in this repository." >&2
  exit 2
fi
