#!/usr/bin/env bash
set -euo pipefail

# Color support
if [ -t 1 ]; then
  GREEN='\033[0;32m'
  RED='\033[0;31m'
  BOLD='\033[1m'
  NC='\033[0m'
else
  GREEN=''
  RED=''
  BOLD=''
  NC=''
fi

CHECK_MARK="${GREEN}✓${NC}"
CROSS_MARK="${RED}✗${NC}"

usage() {
  cat <<EOF
Rigix Development CLI

Usage:
  ./dev.sh <command> [options]

Commands:
  dev       Start Axum server (port 8977) and Vite dev server (port 8978)
  apple     Start Axum server (port 8977), bundle Rigix.app, and launch on macOS (or connect via RIGIX_SERVER_URL)
  serve     Build web UI, compile release server, and serve on port 8978
  docker    Build and launch Rigix container via docker compose
  doctor    Inspect local machine prerequisites (Rust, Cargo, Node, pnpm, Git)
  help      Display this help message

Options:
  -h, --help    Show help
EOF
}

doctor_android() {
  printf "%bChecking Android toolchain prerequisites...%b\n\n" "${BOLD}" "${NC}"
  local errors=0

  # Check JDK 17+
  local java_bin=""
  if [ -n "${JAVA_HOME:-}" ] && [ -x "${JAVA_HOME}/bin/java" ]; then
    java_bin="${JAVA_HOME}/bin/java"
  elif command -v java >/dev/null 2>&1; then
    java_bin="java"
  fi

  if [ -n "$java_bin" ]; then
    local java_ver_raw java_major
    java_ver_raw=$("$java_bin" -version 2>&1 | head -n 1 || true)
    java_major=$(echo "$java_ver_raw" | sed -n 's/[^"]*"\([0-9]*\).*/\1/p')
    if [ -n "$java_major" ] && [ "$java_major" -ge 17 ] 2>/dev/null; then
      printf "  %b JDK: %s\n" "${CHECK_MARK}" "${java_ver_raw}"
    else
      printf "  %b JDK: version 17+ required (found: %s)\n" "${CROSS_MARK}" "${java_ver_raw:-unknown}"
      errors=$((errors + 1))
    fi
  else
    printf "  %b JDK: missing (java command not found)\n" "${CROSS_MARK}"
    errors=$((errors + 1))
  fi

  # Check ANDROID_HOME
  if [ -n "${ANDROID_HOME:-}" ] && [ -d "${ANDROID_HOME}" ]; then
    printf "  %b ANDROID_HOME: %s\n" "${CHECK_MARK}" "${ANDROID_HOME}"
  else
    printf "  %b ANDROID_HOME: missing or not set\n" "${CROSS_MARK}"
    errors=$((errors + 1))
  fi

  # Check adb
  if command -v adb >/dev/null 2>&1; then
    local adb_ver
    adb_ver=$(adb --version 2>&1 | head -n 1 || true)
    printf "  %b adb: %s\n" "${CHECK_MARK}" "${adb_ver}"
  else
    printf "  %b adb: missing (adb command not found)\n" "${CROSS_MARK}"
    errors=$((errors + 1))
  fi

  printf "\n"
  if [ $errors -eq 0 ]; then
    printf "%bAll Android prerequisites satisfied.%b\n" "${GREEN}${BOLD}" "${NC}"
    return 0
  else
    printf "%b%d Android prerequisite(s) missing.%b\n" "${RED}${BOLD}" "$errors" "${NC}" >&2
    return 1
  fi
}

doctor_apple() {
  printf "%bChecking macOS Apple toolchain prerequisites...%b\n\n" "${BOLD}" "${NC}"
  local errors=0

  # Check xcode-select -p
  if command -v xcode-select >/dev/null 2>&1; then
    local xcode_dir
    xcode_dir=$(xcode-select -p 2>/dev/null || true)
    if [ -n "$xcode_dir" ]; then
      printf "  %b xcode-select: %s\n" "${CHECK_MARK}" "${xcode_dir}"
    else
      printf "  %b xcode-select: missing developer directory (run xcode-select --install)\n" "${CROSS_MARK}"
      errors=$((errors + 1))
    fi
  else
    printf "  %b xcode-select: missing (xcode-select command not found)\n" "${CROSS_MARK}"
    errors=$((errors + 1))
  fi

  # Check swift --version
  if command -v swift >/dev/null 2>&1; then
    local swift_out swift_ver
    if swift_out=$(swift --version 2>/dev/null); then
      swift_ver=$(printf "%s\n" "$swift_out" | head -n 1)
      printf "  %b swift: %s\n" "${CHECK_MARK}" "${swift_ver}"
    else
      printf "  %b swift: failed to query version\n" "${CROSS_MARK}"
      errors=$((errors + 1))
    fi
  else
    printf "  %b swift: missing (swift command not found)\n" "${CROSS_MARK}"
    errors=$((errors + 1))
  fi

  printf "\n"
  if [ $errors -eq 0 ]; then
    printf "%bAll macOS Apple prerequisites satisfied.%b\n" "${GREEN}${BOLD}" "${NC}"
    return 0
  else
    printf "%b%d macOS Apple prerequisite(s) missing.%b\n" "${RED}${BOLD}" "$errors" "${NC}" >&2
    return 1
  fi
}

doctor() {
  if [ "${1:-}" = "android" ]; then
    doctor_android
    return $?
  fi
  if [ "${1:-}" = "apple" ]; then
    doctor_apple
    return $?
  fi
  printf "%bChecking local machine prerequisites...%b\n\n" "${BOLD}" "${NC}"
  local errors=0

  # Check Git
  if command -v git >/dev/null 2>&1; then
    local git_ver
    git_ver=$(git --version 2>&1 || true)
    printf "  %b Git: %s\n" "${CHECK_MARK}" "${git_ver}"
  else
    printf "  %b Git: missing (git command not found)\n" "${CROSS_MARK}"
    errors=$((errors + 1))
  fi

  # Check Rust & Cargo
  if command -v rustc >/dev/null 2>&1; then
    local rust_ver
    rust_ver=$(rustc --version 2>&1 || true)
    printf "  %b Rust: %s\n" "${CHECK_MARK}" "${rust_ver}"
  else
    printf "  %b Rust: missing (rustc command not found)\n" "${CROSS_MARK}"
    errors=$((errors + 1))
  fi

  if command -v cargo >/dev/null 2>&1; then
    local cargo_ver
    cargo_ver=$(cargo --version 2>&1 || true)
    printf "  %b Cargo: %s\n" "${CHECK_MARK}" "${cargo_ver}"
  else
    printf "  %b Cargo: missing (cargo command not found)\n" "${CROSS_MARK}"
    errors=$((errors + 1))
  fi

  # Check Node & pnpm
  if command -v node >/dev/null 2>&1; then
    local node_ver
    node_ver=$(node --version 2>&1 || true)
    printf "  %b Node: %s\n" "${CHECK_MARK}" "${node_ver}"
  else
    printf "  %b Node: missing (node command not found)\n" "${CROSS_MARK}"
    errors=$((errors + 1))
  fi

  if command -v pnpm >/dev/null 2>&1; then
    local pnpm_ver
    pnpm_ver=$(pnpm --version 2>&1 || true)
    printf "  %b pnpm: %s\n" "${CHECK_MARK}" "${pnpm_ver}"
  else
    printf "  %b pnpm: missing (pnpm command not found)\n" "${CROSS_MARK}"
    errors=$((errors + 1))
  fi

  printf "\n"
  if [ $errors -eq 0 ]; then
    printf "%bAll prerequisites satisfied.%b\n" "${GREEN}${BOLD}" "${NC}"
    return 0
  else
    printf "%b%d prerequisite(s) missing. Please install required dependencies.%b\n" "${RED}${BOLD}" "$errors" "${NC}"
    return 1
  fi
}

dev() {
  local repo_root
  repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

  printf "%bStarting Rigix dev servers (Axum :8977, Vite :8978)...%b\n" "${BOLD}" "${NC}"

  local server_pid=""
  local web_pid=""

  cleanup() {
    if [ -n "$server_pid" ] && kill -0 "$server_pid" 2>/dev/null; then
      kill -TERM "$server_pid" 2>/dev/null || true
    fi
    if [ -n "$web_pid" ] && kill -0 "$web_pid" 2>/dev/null; then
      kill -TERM "$web_pid" 2>/dev/null || true
    fi
    wait 2>/dev/null || true
  }

  trap cleanup INT TERM EXIT

  (cd "$repo_root/server" && PORT=8977 cargo run --bin server) &
  server_pid=$!

  (cd "$repo_root" && pnpm --filter web dev --port 8978) &
  web_pid=$!

  wait "$server_pid" "$web_pid"
}

apple() {
  local repo_root
  repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

  local has_server_url_override=0
  local server_url="http://localhost:8977"
  if [ -n "${RIGIX_SERVER_URL+x}" ]; then
    has_server_url_override=1
    server_url="$RIGIX_SERVER_URL"
  fi
  local bin_path
  local app_bundle="$repo_root/ui/apple/.build/Rigix.app"

  local app_version
  app_version="$(/usr/libexec/PlistBuddy -c "Print :CFBundleShortVersionString" "$repo_root/ui/apple/Sources/RigixApp/Info.plist")"

  local health_headers=(
    -H "x-session-id: dev-apple-$$"
    -H "x-client-platform: cli"
    -H "x-client-os: macos"
    -H "x-client-version: $app_version"
  )

  apple_check_health() {
    local target_url="$1"
    shift
    curl -sf -o /dev/null --max-time 1 "$@" "$target_url/api/health" 2>/dev/null
  }

  # Fail fast before building if Axum is supposed to start locally and curl is missing or a server is already responding on :8977/api/health.
  if [ "$has_server_url_override" -eq 0 ]; then
    if ! command -v curl >/dev/null 2>&1; then
      printf "%bcurl is required to wait for the local Axum server.%b\n" "${RED}${BOLD}" "${NC}" >&2
      return 1
    fi
    if apple_check_health "$server_url" "${health_headers[@]}"; then
      printf "%bA server is already responding at %s. Stop it or pass RIGIX_SERVER_URL=%s.%b\n" \
        "${RED}${BOLD}" "$server_url" "$server_url" "${NC}" >&2
      return 1
    fi
  fi

  printf "%bBuilding RigixApp for macOS...%b\n" "${BOLD}" "${NC}"
  swift build --package-path "$repo_root/ui/apple" -Xswiftc -warnings-as-errors --product RigixApp
  bin_path="$(swift build --package-path "$repo_root/ui/apple" --show-bin-path)/RigixApp"

  # Assemble a minimal .app bundle so macOS reads Contents/Info.plist (ATS, bundle ID) under CommandLineTools builds.
  rm -rf "$app_bundle"
  mkdir -p "$app_bundle/Contents/MacOS"
  cp "$bin_path" "$app_bundle/Contents/MacOS/RigixApp"
  cp "$repo_root/ui/apple/Sources/RigixApp/Info.plist" "$app_bundle/Contents/Info.plist"

  # Keep PID non-local so the EXIT trap can read it after apple() returns under `set -u`.
  APPLE_SERVER_PID=""

  apple_cleanup() {
    if [ -n "${APPLE_SERVER_PID:-}" ]; then
      local pid="$APPLE_SERVER_PID"
      # Clear PID before signaling so INT/TERM followed by EXIT only signals once.
      APPLE_SERVER_PID=""
      kill -TERM -- "-$pid" 2>/dev/null || kill -TERM "$pid" 2>/dev/null || true
    fi
    wait 2>/dev/null || true
  }

  trap 'apple_cleanup; exit 130' INT
  trap 'apple_cleanup; exit 143' TERM
  trap apple_cleanup EXIT

  # Spawn local Axum only when RIGIX_SERVER_URL is completely unset; set (even empty/whitespace) values defer to RigixApp validation.
  if [ "$has_server_url_override" -eq 0 ]; then
    printf "%bStarting Axum server on :8977...%b\n" "${BOLD}" "${NC}"
    # Enable job control briefly so the background cargo process leads its own process group.
    set -m
    (cd "$repo_root/server" && PORT=8977 exec cargo run --bin server) &
    APPLE_SERVER_PID=$!
    set +m

    # Poll /api/health up to 120 times (0.5s sleep, 1s request timeout) until HTTP <400 or Axum exits.
    local attempts=0
    while ! apple_check_health "$server_url" "${health_headers[@]}"; do
      if ! kill -0 "$APPLE_SERVER_PID" 2>/dev/null; then
        printf "%bAxum server exited before becoming reachable.%b\n" "${RED}${BOLD}" "${NC}" >&2
        return 1
      fi
      attempts=$((attempts + 1))
      if [ "$attempts" -ge 120 ]; then
        printf "%bTimed out waiting for Axum server at %s.%b\n" "${RED}${BOLD}" "$server_url" "${NC}" >&2
        return 1
      fi
      sleep 0.5
    done
  fi

  # Run the binary directly (not via `open`) so it stays attached and exiting triggers cleanup.
  # Forward RIGIX_SERVER_URL only when explicitly provided so default runs exercise AppConfiguration's absent-key path.
  local display_url="$server_url"
  if [ -z "$server_url" ]; then
    display_url="<empty>"
  elif [ -z "${server_url//[[:space:]]/}" ]; then
    display_url="<whitespace-only>"
  elif [[ "$server_url" == *"@"* || "$server_url" == *"?"* ]]; then
    display_url="<redacted-override>"
  fi
  printf "%bLaunching Rigix.app (%s)...%b\n" "${BOLD}" "$display_url" "${NC}"
  if [ "$has_server_url_override" -eq 1 ]; then
    RIGIX_SERVER_URL="$server_url" "$app_bundle/Contents/MacOS/RigixApp"
  else
    "$app_bundle/Contents/MacOS/RigixApp"
  fi
}

serve() {
  local repo_root
  repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

  printf "%bBuilding web UI and compiling release server...%b\n" "${BOLD}" "${NC}"
  (cd "$repo_root" && pnpm --filter web build)

  printf "%bStarting Rigix server on port 8978...%b\n" "${BOLD}" "${NC}"
  (cd "$repo_root/server" && PORT=8978 cargo run --release --bin server)
}

docker_cmd() {
  local repo_root
  repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

  printf "%bBuilding and launching Rigix container...%b\n" "${BOLD}" "${NC}"
  (cd "$repo_root" && docker compose up -d --build)
}

main() {
  local cmd="${1:-}"

  case "$cmd" in
    dev)
      dev
      ;;
    apple)
      apple
      ;;
    serve)
      serve
      ;;
    docker)
      docker_cmd
      ;;
    doctor)
      shift
      doctor "${1:-}"
      ;;
    help|--help|-h)
      usage
      exit 0
      ;;
    "")
      usage
      exit 1
      ;;
    *)
      echo "Error: Unknown command '$cmd'. Run './dev.sh help' for usage." >&2
      exit 1
      ;;
  esac
}

main "$@"
