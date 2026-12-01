# Issue Tracker: Kaneo MCP Protocol

Rigix uses **Kaneo** via Model Context Protocol (MCP) as its issue tracking system. Issues and decision tickets are tracked as Kaneo tasks.

## Protocol & Discovery

- **Identity & Workspace**: Discover identity and active workspace dynamically via MCP (`whoami`, `list_workspaces`, `list_projects`). Confine git commits strictly to repository assets.
- **Frontier Query**: Find actionable work by querying tasks where status is `to-do` and all upstream blocking task relations are satisfied (`done`).
- **Claiming Tasks**: Claim any task before starting work by querying `whoami`, assigning the task to self via `update_task_assignee`, and moving its status to `in-progress` via `update_task_status`.
- **Status Updates**: Park tickets at `blocked-on-user` ("Waiting for User") for approval gates and after `rigix-ticket-review`. Only `rigix-ship` (upon explicit user invocation/approval) moves a ticket to `done`.

## Syncing Thread to Kaneo Comments
1. Read this thread's conversation (`t3_thread_read`).
2. Read existing comments on the ticket (`list_task_comments`).
3. Add, edit, update, or delete comments so the ticket accurately reflects all user pushbacks, design pivots, and decisions in the thread.
4. Treat each `"Conversation mode ON"` → `"Conversation mode OFF"` block (`docs/agents/conversation-mode.md`) as one unit and write a single `### Interaction` comment for it.
