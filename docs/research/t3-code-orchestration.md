# T3 Code Orchestration & Context Handoffs

Reference notes on T3 Code's thread lifecycle, compaction, and subagent orchestration primitives. For underlying Gemini 4 Hydrogen and Antigravity runtime mechanics, see `docs/research/gemini-hydrogen.md`.

---

## 1. Portable Handoff Limits & Compaction

- **Portable Handoff Limits**:
  - `T3CODE_CONTEXT_HANDOFF_TOKEN_CAP`: default **16,000 tokens**, configurable range **1,024 to 64,000 tokens**.
  - Imported history ceiling: **64,000 bytes**.
- **Persistent Raw History vs. Trimmed Active Window**: Active LLM context is trimmed/compacted, while T3 Code's underlying local state retains full historical timeline items. Tools like `t3_thread_read` and `t3_thread_list` retrieve exact historical segments on demand to recover nuances or outputs omitted from the active window.
- **Portable Handoffs (Model/Provider Switching, Forking, or Headroom Exhaustion)**:
  - Short conversations transfer intact; longer histories prioritize: (a) the original request, (b) recent user/assistant turns, and (c) key activity (such as command outcomes).
  - Omitted history is referenced so the agent can pull saved messages on demand via `t3_thread_read`.
  - Strips private reasoning traces, raw tool internals, and bulky attachments.
  - When target headroom is exhausted, T3 Code provisions a fresh provider session bounded by `T3CODE_CONTEXT_HANDOFF_TOKEN_CAP`.
- **Same-Provider Compaction**: Triggers near upper window thresholds (or on stale/idle threads depending on settings), purging stale tool traces, summarizing middle turns, and keeping the recent tail verbatim.

---

## 2. Orchestration Primitives

- **`t3_thread_transfer` (`fork` & `merge_back`)**:
  - `fork`: Branches an active session from a stable checkpoint or response into a child thread (with optional isolated worktree/branch) to test radical alternatives or debugging hypotheses without polluting the parent timeline.
  - `merge_back`: Transfers validated delta context/decisions back into a related target/parent thread in the same project while leaving failed experiments out of parent history.
- **`delegate_task`**: Spawns tracked child threads (supports `isolation: "worktree"`). Watch for **leaf context bloat** if child threads inherit heavy orchestrator system prompts and full tool lists; mitigate with lean runtime instructions or tool restrictions.
- **Antigravity ACP Integration**: T3 Code wraps unmodified ACP runtimes (including Antigravity), so `AGENTS.md`, `CLAUDE.md` symlinks, `.agents/hooks.json`, and MCP servers work seamlessly.
