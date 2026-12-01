# Conversation Mode

Active from `"Conversation mode ON"` until `"Conversation mode OFF"`.

## On `"Conversation mode ON"`
1. **Clean working tree**: If there are uncommitted changes, create a WIP commit (`wip(RGX-<id>): pause for conversation`) so the branch is clean.
2. **No code changes**: Do not edit, format, or commit any code files while Conversation Mode is active.
3. **Hold off Kaneo comments**: Do not post `### Interaction` comments during the conversation block.
4. **Answer straight**: Answer questions directly without sidestepping, distracting, or defending mistakes—state clearly if the agent got something wrong.

## On `"Conversation mode OFF"`
1. **Summarize as one unit**: Post a single `### Interaction` comment on the active Kaneo ticket covering the entire `ON → OFF` conversation block (decisions, pushbacks, and conclusions).
2. **Resume work**: Continue normal execution.
