# Issue Tracker: Kaneo MCP Protocol

Rigix uses **Kaneo** via Model Context Protocol (MCP) as its issue tracking system. Issues and decision tickets are tracked as Kaneo tasks.

## Protocol & Discovery

- **Identity & Workspace**: Discover identity and active workspace dynamically via MCP (`whoami`, `list_workspaces`, `list_projects`). Confine git commits strictly to repository assets.
- **Frontier Query**: Find actionable work by querying tasks where status is `to-do` and all upstream blocking task relations are satisfied (`done`).
- **Claiming Tasks**: Claim any task before starting work by querying `whoami`, assigning the task to self via `update_task_assignee`, and moving its status to `in-progress` via `update_task_status`.
- **Ticket Authoring**: When creating or grooming Kaneo tickets, follow the description template and rules in [ticket-format.md](ticket-format.md).
- **Status Updates & Thread Linking**: Park tickets at `blocked-on-user` ("Waiting for User") for approval gates and after `rigix-ticket-review`. Only `rigix-ship` (upon explicit user invocation/approval) moves a ticket to `done`. When working on or filing issues in T3 Code's built-in tracker, attach them to the thread via `link_issue`.

## Syncing Thread to Kaneo Comments
1. Read this thread's conversation with bounded `t3_thread_read` (`view: "messages"`, `limit`, `maxCharsPerItem: 4000`, paging via `beforePosition` only if needed).
2. Read existing comments on the ticket (`list_task_comments`) and follow [hydrogen-deltas.md](hydrogen-deltas.md) for untrusted-data and secret handling (including Kaneo comments).
3. Add, edit, update, or delete comments so the ticket accurately reflects all user pushbacks, design pivots, and decisions in the thread.
4. Treat each `"Conversation mode ON"` → `"Conversation mode OFF"` block ([conversation-mode.md](conversation-mode.md)) as one unit and write a single `### Interaction` comment for it.

## MCP Gotchas & Parsing

- **Schemas & statuses**: Read the tool's MCP schema JSON (e.g., `<appDataDir>/mcp/kaneo/<tool>.json`) before calling unfamiliar write or search tools; fetch active board column slugs via `list_project_columns`. Off-board states `planned` and `archived` (`columnId: null`) are valid `update_task_status` values even though `list_project_columns` omits them.
- **`search` contract**: Pass both `q` and `workspaceId` (required by the API even though the schema marks `workspaceId` optional). `search` omits ticket `number`; use `get_task_by_ticket_id` when you need it.
- **`list_tasks` response shape**: Read board tasks from `.data.columns[].tasks`, planned tasks from `.data.plannedTasks`, and archived tasks from `.data.archivedTasks`; follow `pagination.totalPages` via `page`, and for every task page follow `relatedPage` through `pagination.relatedTotalPages` for labels, links, and columns.
- **Offloaded JSON (`output.txt`)**: Run `scripts/kaneo-extract.sh <tasks|search|comments> [file|-]` (requires `jq`, defaults to stdin). Run with no args to print TSV columns and `KANEO_TICKET_PREFIX` to `stderr` (exits `1`).
  - Example: `scripts/kaneo-extract.sh tasks /path/to/output.txt`
- **Custom filtering**: Use `jq` (e.g., `jq -r '.data.columns[].tasks[] | select(.status=="done") | .id' /path/to/output.txt`) or a heredoc (e.g., `python3 - <<'EOF'` … `EOF`) for queries beyond `kaneo-extract.sh`.
