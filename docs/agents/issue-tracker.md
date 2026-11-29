# Issue Tracker: Kaneo MCP Protocol

Rigix uses **Kaneo** via Model Context Protocol (MCP) as its issue tracking system. Issues and decision tickets are tracked as Kaneo tasks.

## Protocol & Discovery

- **Identity & Workspace**: Discover identity and active workspace dynamically via MCP (`whoami`, `list_workspaces`, `list_projects`). Confine git commits strictly to repository assets.
- **Frontier Query**: Find actionable work by querying tasks where status is `to-do` and all upstream blocking task relations are satisfied (`done`).
- **Claiming Tasks**: Claim any task before starting work by querying `whoami`, assigning the task to self via `update_task_assignee`, and moving its status to `in-progress` via `update_task_status`.
- **Status Updates**: Park tickets at `blocked-on-user` ("Waiting for User") for approval gates and after `rigix-ticket-review`. Only `rigix-ship` (upon explicit user invocation/approval) moves a ticket to `done`.
