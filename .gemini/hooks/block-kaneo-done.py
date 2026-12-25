#!/usr/bin/env python3
"""PreToolUse hook blocking Kaneo `done` transitions without review and completed ACs."""

import glob
import json
import os
import re
import sys
import urllib.error
import urllib.parse
import urllib.request


def load_kaneo_credentials() -> tuple[str, str] | None:
    """Resolve Kaneo API URL and key from env or local Antigravity MCP configs."""
    url = os.environ.get("KANEO_API_URL", "").strip()
    key = os.environ.get("KANEO_API_KEY", "").strip()
    if url and key:
        return url.rstrip("/"), key

    candidates = [
        os.path.join(os.environ.get("GEMINI_HOME", os.path.expanduser("~/.gemini")), "antigravity", "mcp_config.json"),
        os.path.expanduser("~/.gemini/antigravity/mcp_config.json"),
        *sorted(glob.glob(os.path.expanduser("~/.t3/userdata/providers/antigravity/*/config/mcp_config.json"))),
    ]
    for path in candidates:
        if not os.path.isfile(path):
            continue
        try:
            with open(path, encoding="utf-8") as fh:
                data = json.load(fh)
            kaneo = data.get("mcpServers", data).get("kaneo", {})
            env = kaneo.get("env", {})
            c_url = str(env.get("KANEO_API_URL", "")).strip()
            c_key = str(env.get("KANEO_API_KEY", "")).strip()
            if c_url and c_key:
                return c_url.rstrip("/"), c_key
        except (OSError, json.JSONDecodeError, AttributeError):
            continue
    return None


def extract_kaneo_write(payload: dict) -> tuple[str, str] | None:
    """Return `(task_id, status)` if payload sets a Kaneo task status; else None."""
    tool_name = str(payload.get("tool_name", ""))
    tool_input = payload.get("tool_input")
    if not isinstance(tool_input, dict):
        return None

    if tool_name == "call_mcp_tool":
        if tool_input.get("ServerName") != "kaneo":
            return None
        mcp_tool = tool_input.get("ToolName")
        args = tool_input.get("Arguments")
    elif tool_name in ("mcp__kaneo__update_task_status", "mcp__kaneo__update_task"):
        mcp_tool = tool_name
        args = tool_input
    else:
        return None

    if mcp_tool not in ("update_task_status", "update_task", "mcp__kaneo__update_task_status", "mcp__kaneo__update_task"):
        return None
    if not isinstance(args, dict):
        return None

    task_id = args.get("taskId")
    status = args.get("status")
    if isinstance(task_id, str) and isinstance(status, str):
        return task_id, status
    return None


def fetch_json(url: str, key: str) -> object:
    """Perform an authenticated GET request against the Kaneo API."""
    req = urllib.request.Request(
        url,
        headers={
            "Authorization": f"Bearer {key}",
            "Accept": "application/json",
            "User-Agent": "rigix-hook/1.0",
        },
        method="GET",
    )
    with urllib.request.urlopen(req, timeout=10) as resp:
        return json.loads(resp.read().decode("utf-8"))


def has_unchecked_ac(description: str) -> bool:
    """Return True if any `- [ ]` checkbox appears in `### Acceptance Criteria` (or description)."""
    in_ac = False
    found_ac_section = False
    for line in description.splitlines():
        stripped = line.strip()
        if re.match(r"^###\s+Acceptance Criteria\b", stripped, re.IGNORECASE):
            in_ac = True
            found_ac_section = True
            continue
        if in_ac and re.match(r"^#{1,3}\s+", stripped):
            in_ac = False
        if in_ac and re.match(r"^[-*]\s+\[\s\]", stripped):
            return True
    if not found_ac_section:
        return any(re.match(r"^[-*]\s+\[\s\]", l.strip()) for l in description.splitlines())
    return False


def main() -> int:
    raw = sys.stdin.read().strip()
    if not raw:
        return 0
    try:
        payload = json.loads(raw)
    except json.JSONDecodeError:
        return 0

    write = extract_kaneo_write(payload)
    if write is None:
        return 0

    task_id, status = write
    if status.strip().lower() != "done":
        return 0

    creds = load_kaneo_credentials()
    if creds is None:
        print("Blocked: cannot verify Kaneo review/AC state (KANEO_API_URL/KANEO_API_KEY unavailable).", file=sys.stderr)
        return 2

    api_url, api_key = creds
    api_url = api_url.removesuffix("/api")
    encoded_id = urllib.parse.quote(task_id, safe="")
    try:
        task = fetch_json(f"{api_url}/api/task/{encoded_id}", api_key)
        comments = fetch_json(f"{api_url}/api/comment/{encoded_id}", api_key)
    except (urllib.error.URLError, TimeoutError, json.JSONDecodeError, ValueError) as exc:
        print(f"Blocked: failed to verify Kaneo task '{task_id}' before closing to 'done': {exc}", file=sys.stderr)
        return 2

    if not isinstance(task, dict) or not isinstance(comments, list):
        print("Blocked: unexpected Kaneo API response shape when verifying 'done' transition.", file=sys.stderr)
        return 2

    description = str(task.get("description") or "")
    if has_unchecked_ac(description):
        print("Blocked: cannot close ticket to 'done' while Acceptance Criteria checkboxes (- [ ]) remain unchecked.", file=sys.stderr)
        return 2

    comment_texts = [str(c.get("content") or "") for c in comments if isinstance(c, dict)]
    if not any("### Ticket Review:" in text for text in comment_texts):
        print("Blocked: only /rigix-ticket-review can close a ticket to 'done' (missing '### Ticket Review:' comment).", file=sys.stderr)
        return 2
    if not any("### Final Summary & Learnings:" in text for text in comment_texts):
        print("Blocked: missing '### Final Summary & Learnings:' comment required before moving ticket to 'done'.", file=sys.stderr)
        return 2

    return 0


if __name__ == "__main__":
    sys.exit(main())
