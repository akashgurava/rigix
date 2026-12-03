# Hydrogen Deltas for `writing-for-agents`

Apply these Gemini 4 Hydrogen + Antigravity/T3 Code overrides (grounded in `docs/research/gemini-hydrogen.md`) whenever authoring or reviewing `AGENTS.md`, skills, or agent docs (including via `writing-for-agents`):

1. **Token-0 Static Prefix**: Keep `AGENTS.md` and tool definitions static and identical at the top of context so Hydrogen's 4,096-token implicit KV cache hits across turns. Place dynamic data (timestamps, run IDs, volatile inputs) at the end.
2. **End-of-Turn `<CONSTRAINTS>` for Hard Rules**: For task-level prompts, bookend hard operational or formatting rules in a `<CONSTRAINTS>` block at the end of the user turn rather than burying them mid-prompt.
3. **Hooks Over Prose Guardrails**: Move hard prohibitions (edit locks, forbidden commands, completion gates) into `.agents/hooks.json` or linters—prose rules alone drift in long tool loops.
4. **Root `AGENTS.md` Size Ceiling**: Target **60–100 lines** (hard ceiling **150 lines**, **500–2,000 tokens**, **< 150–200 instructions**); every line multiplies across agent loop turns.
5. **No Prose CoT**: Control reasoning depth via `thinking_level` (`low` / `medium` / `high` / `xhigh`) instead of prose step-by-step instructions. Note that `xhigh` increases output verbosity.
6. **Few-Shot & Token-Starter Formatting**: For strict output layouts (tables, JSON, no-preamble replies), provide 1–2 `Input → Output` examples and a token-starter mandate (e.g., *"Begin directly with..."*) instead of relying on prose descriptions alone.
7. **Local `## Response Style` Overrides**: For skills (`.agent/skills/*/SKILL.md`) and modes (`docs/agents/*.md`) that need custom output layouts or caps, declare a body `## Response Style` section (never in `SKILL.md` YAML frontmatter) with up to 3 delta-only elements: **Token-starter**, **Layout / Cap**, and optional **Template**. Global `AGENTS.md` `## Response Style` (`Audience`, `Facts First`, `Ordering`, no outros) remains the always-on baseline; when both a Mode and a Skill are active, Mode governs chat caps while Skill supplies domain-specific output blocks.
