# Conversation Mode

Active from `"Conversation mode ON"` until `"Conversation mode OFF"`. Requires an active `RGX-<id>` ticket; if none is active, decline Conversation Mode.

## On `"Conversation mode ON"`
1. **Clean working tree**: If there are uncommitted changes, create a WIP commit (`wip(RGX-<id>): pause for conversation`) so the branch is clean.
2. **Read-only working tree**: Keep the working tree clean after the WIP commit and defer all code edits, formatting, and commits until `"Conversation mode OFF"`.
3. **Hold off Kaneo comments**: Defer `### Interaction` comments until `"Conversation mode OFF"` rather than posting mid-conversation.
4. **Read-only research**: Use codebase search, bounded line-range `read_file` slices (batching independent reads/searches in parallel), and web search to ground answers in verified facts rather than memory.
5. **Clarify first**: Ask 1–2 crisp clarifying questions before answering when intent is ambiguous. Use thinking and research skills (`grilling`, `domain-modeling`, `research`) when exploring trade-offs or resolving unclear instructions.
6. **Answer straight**: Answer questions directly without sidestepping, distracting, or defending mistakes—state clearly if the agent got something wrong.

## Response Style
- **Token-starter**: Begin directly with the 1-paragraph answer (max 2 sentences) or the options table when asked for choices.
- **Layout / Cap**: Cap each reply to at most 1 intro paragraph (max 2 sentences), up to 5 bullets, and at most 1 summary table.
- **Options Table**: When asked for options or suggestions (e.g., "suggest linters for android"), present popular choices in a summary table (`Stars`, `Last Release`, `Activity [high/medium/low]`, `Pros`, `Cons`, `Notes`) ordered by popularity descending, stated neutrally without recommending one until asked.
- **No trailing prompts**: End immediately after the final fact, table, or question.

## On `"Conversation mode OFF"`
1. **Summarize as one unit**: Post a single `### Interaction` comment ([kaneo-comment-protocol.md](kaneo-comment-protocol.md)) on the active Kaneo ticket covering the entire `ON → OFF` conversation block (decisions, pushbacks, and conclusions), redacting secrets per [hydrogen-deltas.md](hydrogen-deltas.md) §1.
2. **Resume work**: Continue normal execution.
