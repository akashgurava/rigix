# Issue Tracker: Kaneo MCP Protocol

Rigix uses **Kaneo** via Model Context Protocol (MCP) as its issue tracking system. Issues and decision tickets are tracked as Kaneo tasks.

## Protocol & Discovery

- **Identity & Workspace**: Discover identity and active workspace dynamically via MCP (`whoami`, `list_workspaces`, `list_projects`).
- **Commit Scope**: Format commit messages per the [kaneo-comment-protocol.md](kaneo-comment-protocol.md) Commit Taxonomy.
- **Frontier Query**: Find actionable work by querying tasks where status is `to-do` and all upstream blocking task relations are satisfied (`done`).
- **Claiming Tasks**: Claim any task before starting work by querying `whoami`, assigning the task to self via `update_task_assignee`, and moving its status to `in-progress` via `update_task_status`.
- **Ticket & Branch Checklist**: Claim (`whoami` + `update_task_assignee` + `in-progress`) -> clean tree & `feat/RGX-<id>-<slug>` from `<base_branch>` -> `### Assignment` with `- **Thread**: <threadId>` -> `### Interaction` on pivots -> `blocked-on-user` gates; only `/rigix-ticket-review` closes to `done`.
- **Ticket Authoring**: When creating or grooming Kaneo tickets, follow the description template and rules in [ticket-format.md](ticket-format.md).
- **Non-Diffable Description Gate**: Require explicit user approval before editing an active ticket's Kaneo description (except routine `- [x]` AC checkbox updates in `/rigix-ticket-review`).
- **Flexible Scope & Unrequested Edits**: Keep `docs/research/*` read-only by default. Log user-approved unscoped edits via `### Interaction` plus an approved description update; retro-log any unrequested agent changes via `### Interaction`.
- **Evidence Citation**: Cite the exact `rg` or CLI command and observed count/output before claiming anything is absent or compliant.
- **Status Updates**: Park tickets at `blocked-on-user` ("Waiting for User") for approval gates. Only `/rigix-ticket-review` (upon explicit user approval) moves a ticket to `done`.
- **Thread Linking**: When working on or filing issues in T3 Code's built-in tracker, attach them to the thread via `link_issue`.

## Syncing Thread to Kaneo Comments
Follow [.agent/skills/rigix-ticket-review/SKILL.md](../../.agent/skills/rigix-ticket-review/SKILL.md) for T3 thread read parameters, append-only `create_task_comment` sync rules, and required sync categories.
- Treat each `"Conversation mode ON"` → `"Conversation mode OFF"` block ([conversation-mode.md](conversation-mode.md)) as one unit and write a single `### Interaction` comment for it.

## MCP Gotchas & Parsing

- **Schemas & statuses**: Read the tool's MCP schema JSON (e.g., `<appDataDir>/mcp/kaneo/<tool>.json`) before calling unfamiliar write or search tools; fetch active board column slugs via `list_project_columns`. Off-board states `planned` and `archived` (`columnId: null`) are valid `update_task_status` values even though `list_project_columns` omits them.
- **`search` contract**: Pass both `q` and `workspaceId` (required by the API even though the schema marks `workspaceId` optional). `search` omits ticket `number`; use `get_task_by_ticket_id` when you need it.
- **`list_tasks` response shape**: Read board tasks from `.data.columns[].tasks`, planned tasks from `.data.plannedTasks`, and archived tasks from `.data.archivedTasks`; follow `pagination.totalPages` via `page`, and for every task page follow `relatedPage` through `pagination.relatedTotalPages` for labels, links, and columns.
- **Offloaded JSON (`output.txt`)**: Run `scripts/kaneo-extract.sh <tasks|search|comments> [file|-]` (requires `jq`, defaults to stdin). Run with no args to print TSV columns and `KANEO_TICKET_PREFIX` to `stderr` (exits `1`).
  - Example: `scripts/kaneo-extract.sh tasks /path/to/output.txt`
- **Custom filtering**: Use `jq` (e.g., `jq -r '.data.columns[].tasks[] | select(.status=="done") | .id' /path/to/output.txt`) or a heredoc (e.g., `python3 - <<'EOF'` … `EOF`) for queries beyond `kaneo-extract.sh`.
