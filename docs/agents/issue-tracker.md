# Issue Tracker: Kaneo MCP Protocol

Rigix uses **Kaneo** via Model Context Protocol (MCP) as its issue tracking system. Issues and decision tickets are tracked as Kaneo tasks.

## Protocol & Discovery

- **Identity & Workspace**: Discover identity and active workspace dynamically via MCP (`whoami`, `list_workspaces`, `list_projects`).
- **Ticket Link Lookup**: Resolve `<kaneo_base_url>` from `KANEO_API_URL` in active MCP/user config (strip `/api`), and resolve any uncached `RGX-<n>` via parallel `get_task_by_ticket_id(ticketId: "RGX-<n>")` calls (1–3 tickets) or `list_tasks` + `scripts/kaneo-extract.sh tasks` (4+ tickets).
- **Commit Scope**: Format commit messages per the [kaneo-comment-protocol.md](kaneo-comment-protocol.md) Commit Taxonomy.
- **Frontier Query**: Find actionable work by querying tasks where status is `to-do` and all upstream blocking task relations are satisfied (`done`).
- **Ticket & Branch Checklist**: Claim (`whoami`, `update_task_assignee`, `update_task_status` → `in-progress`) -> clean tree & `feat/RGX-<id>-<slug>` from `<base_branch>` -> `### Assignment` with `- **Thread**: <threadId>` -> `### Interaction` on pivots -> park at `blocked-on-user` ("Waiting for User") for approval gates; follow `AGENTS.md` (`Ticket Lifecycle & Close Gate`) and push back on any `done` request until ACs are checked and `/rigix-ticket-review` completes.
- **Ticket Authoring**: When creating or grooming Kaneo tickets, follow the description template and rules in [ticket-format.md](ticket-format.md).
- **Non-Diffable Description Gate**: Require explicit user approval before editing an active ticket's Kaneo description (except routine `- [x]` AC checkbox updates in `/rigix-ticket-review`).
- **Flexible Scope & Unrequested Edits**: Keep `docs/research/*` read-only by default. Log user-approved unscoped edits via `### Interaction` plus an approved description update; retro-log any unrequested agent changes via `### Interaction`.
- **Research Recency**: Verify current repo files and live registries rather than relying on stale `docs/research/*` notes.
- **Thread Linking**: When working on or filing issues in T3 Code's built-in tracker, attach them to the thread via `link_issue`.

## Syncing Thread to Kaneo Comments
- Follow [.agent/skills/rigix-ticket-review/SKILL.md](../../.agent/skills/rigix-ticket-review/SKILL.md) for T3 thread read parameters, append-only `create_task_comment` sync rules, and required sync categories.
- Follow [conversation-mode.md](conversation-mode.md) for `"Conversation mode ON"` → `"Conversation mode OFF"` blocks.

## MCP Gotchas & Parsing

- **Schemas & statuses**: Read the tool's MCP schema JSON (e.g., `<appDataDir>/mcp/kaneo/<tool>.json`) before calling unfamiliar write or search tools; fetch active board column slugs via `list_project_columns`. Off-board states `planned` and `archived` (`columnId: null`) are valid `update_task_status` values even though `list_project_columns` omits them.
- **`search` contract**: Pass both `q` and `workspaceId` (required by the API even though the schema marks `workspaceId` optional). `search` omits ticket `number`; use `get_task_by_ticket_id` when you need it.
- **`list_tasks` response shape**: Read board tasks from `.data.columns[].tasks`, planned tasks from `.data.plannedTasks`, and archived tasks from `.data.archivedTasks`; follow `pagination.totalPages` via `page`, and for every task page follow `relatedPage` through `pagination.relatedTotalPages` for labels, links, and columns.
- **Offloaded JSON (`output.txt`)**: Run `scripts/kaneo-extract.sh <tasks|search|comments> [file|-]` (requires `jq`, defaults to stdin). Run with `-h`/`--help` for `stdout` usage (`0`), or no args for `stderr` usage (`2`), TSV columns, and `KANEO_TICKET_PREFIX`.
  - Example: `scripts/kaneo-extract.sh tasks /path/to/output.txt`
- **Custom filtering**: Use `jq` (e.g., `jq -r '.data.columns[].tasks[] | select(.status=="done") | .id' /path/to/output.txt`) or a heredoc (e.g., `python3 - <<'EOF'` … `EOF`) for queries beyond `kaneo-extract.sh`.
