# Gemini 4 Hydrogen & Antigravity Research

Technical reference on Gemini 4 Hydrogen (`gemini-4-hydrogen`), `thinking_level` mechanics, prompting, tool-calling reliability, and Google Antigravity harness behavior.

> **Related Docs**: Generic `AGENTS.md`/`SKILL.md` & token-budget patterns live in [agent-harness-patterns.md](file:///Users/akash/Documents/projects/rigix/docs/research/agent-harness-patterns.md); T3 Code orchestration in [t3-code-orchestration.md](file:///Users/akash/Documents/projects/rigix/docs/research/t3-code-orchestration.md); TDD handoffs in [tdd-handoff-protocol.md](file:///Users/akash/Documents/projects/rigix/docs/agents/tdd-handoff-protocol.md).

---

## 1. Model Specifications & API Mechanics

- **Unified Context Window**: **1,048,576 tokens (1M)** aggregating input tokens, billable internal thinking/reasoning tokens, function/tool calls, and final outputs.
- **Pricing & Throughput**: **$1.50 / 1M input tokens** and **$7.50 / 1M output tokens** (thinking tokens are billed at the output rate across all tiers); ~2.5x–2.8x faster than previous flash-tier generations.
- **Output Limits & Continuation**:
  - Synchronous foreground decodes default to **65,536 tokens** (streaming) or **32,768 tokens** (non-streaming HTTP).
  - Long decodes extend up to the 1M unified limit (minus input tokens) via `background=true` or `continuationToken` on `v1beta1`. When hit, the response stops with `finishReason: "CONTINUATION"` (or `MAX_TOKENS` in deep reasoning) and returns `candidates[].continuationToken`. Resend the **original** request payload with top-level `continuationToken` (do not append partial output text); `google-genai` SDKs enable `automatic_continuation` by default.
  - *Note*: `16,384` (and `8,192`) are legacy wrapper caps from older tiers; Google's Gemini 4 Hydrogen docs advise raising hardcoded low caps to `65,536`.
- **Interactions API vs. `GenerateContent`**:
  - `client.interactions.create(...)` defaults to `store=True`, saving execution state server-side and returning `interaction.id` so subsequent turns pass `previous_interaction_id` + only new `input` (improving cache hits and avoiding full history serialization). Setting `store=False` enables Zero Data Retention (ZDR) stateless mode.
  - Raise `max_output_tokens` (e.g., 32,768 or 65,536) so internal reasoning traces aren't truncated. Strip legacy `temperature`/`top_p` tweaks, `minimal`, and `thinking_budget` (ignored or rejected with **HTTP 400**).
- **Multimodal & Native Office Docs**: Accepts text, audio, video, images, PDFs, plus native Microsoft Office (`.docx`, `.pptx`, `.xlsx`) and OpenDocument (`.odt`, `.odp`, `.ods`) files inline or from Cloud Storage. Edge-case multimodal inputs can occasionally trigger false-positive safety refusals.

---

## 2. `thinking_level` Mechanics & Multi-Turn Budget

- **Four Tiers**: `low`, `medium`, `high` *(default)*, `xhigh`. Reasoning is **always on** (cannot be disabled). OpenAI-compatible `reasoning_effort` maps directly to `thinking_level` (some third-party adapters need updates for `xhigh`).
- **Prompting Rule**: Never write prose CoT (*"think step-by-step very carefully"*); control reasoning depth exclusively via `thinking_level`. Output structure (e.g., JSON) is not controlled by `thinking_level` and must be enforced via `response_schema`.

### Quantitative Scaling & Tier Comparison

| Tier | Default | AA Intelligence Index | Cost / Eval Task | Latency & TTFT | Reasoning, Tool & Failure Profile | Best Suitable For |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| **`low`** | No | ~27 | ~$0.29 | Lowest TTFT & end-to-end latency | Minimal internal budget; fastest tool routing, but sharp accuracy drop on multi-step logic. | High-volume, simple tasks (extraction, classification, syntax lookups, fast chat) |
| **`medium`** | No | ~41 | ~$0.80 | Moderate | Controlled context growth; rapid, latency-sensitive tool-calling loops; drops accuracy on deep architectural debugging. | Interactive coding, straightforward docs, rapid tool-calling loops |
| **`high`** | **Yes** | ~51 | ~$1.87 | Noticeable initial TTFT wait | Steady context growth (prune past ~10–20 heavy turns); tuned for standard agent loops; can loop if tool outputs are unpruned or `thoughtSignature` is dropped. | Everyday coding, bug fixing, multi-file refactoring, standard autonomous loops |
| **`xhigh`** | No | ~54 | ~$3.16 | High latency (often near-doubling duration) | **"`xhigh` Multiplier"**: Generates tens of thousands of thinking tokens before a single tool call; high verbosity; **overthinking** on simple prompts bloats cost/tokens without quality gains. | Complex architectural debugging, hard math/race conditions, edge-case tasks where `high` fails |

### Multi-Turn Accumulation & Mitigations
- **Geometric / Quadratic-Like Scaling**: In stateless multi-turn loops, turn $k$ re-processes turns $1 \dots k-1$. Heavy `xhigh` reasoning early in a loop compounds both immediate output cost and carried-forward context footprint.
- **`thoughtSignature` Round-Tripping**: Gemini 3/4 emits encrypted `thoughtSignature` (snake_case: `thought_signature`) payloads on `candidates[0].content.parts[i]` (for parallel function calls, generally on the first `functionCall` part). In stateless loops, it must be echoed byte-for-byte under `role: "model"` on the exact `Part`; omitting or altering it triggers `400 Bad Request` (`thought signature is not valid`) or repetition/stalling loops. For synthetic/mocked history, documented bypass strings are `"context_engineering_is_the_way_to_go"` or `"skip_thought_signature_validator"`. Prefer the stateful **Interactions API** (`store=True`, `previous_interaction_id`) or `google-genai` SDKs (which handle this automatically).
- **200k+ Token Channel-Delimiter Breakdown**: In ultra-long loops approaching **200k+ tokens**, stop-token or channel-boundary degradation can bleed the thought channel into the response channel or trigger recursive turn impersonation.
- **Dynamic Routing & Circuit-Breakers**: Route planning/root-cause diagnosis to `high`/`xhigh` and step down to `medium`/`low` for iterative execution. Enforce max-turn caps per micro-loop (e.g., 4–6 tool-call turns) and repetition detection.

---

## 3. Prompting, Formatting & Token-0 Caching

### What Works Reliably
1. **Static-to-Volatile Ordering & Token-0 Implicit Caching**: Explicit caching (`cachedContents` / `caches.create`) is **unsupported** on Gemini 4 Hydrogen. Automatic durable implicit caching activates for shared prefixes of **4,096+ tokens** (up to 95% input discount), evaluated sequentially from Token 0 (`Token 0 -> system_instruction -> tools -> contents`). Keep static rules, tool schemas, and codebase references immutable at the top; push volatile metadata (timestamps, turn counters, active error logs) to the absolute end.
2. **Positive Constraints & "Token-Starter" Mandates**: Frame rules affirmatively by stating *what* to do and *how* to begin (e.g., *"Begin your response immediately with the first findings heading"* or *"The very first character of your output must be `|`"*). Negative constraints alone (*"Do not…"*) activate forbidden concepts in token prediction and drift under tight execution loops.
3. **Modular Delimiters & End-of-Turn `<CONSTRAINTS>` Blocks**: Use clear Markdown headings (`# Role`, `# Constraints`, `# Output Format`) or XML tags (`<format>`, `<CONSTRAINTS>`). Place context/data first and put final task + hard rules in a `<CONSTRAINTS>` block at the end of the user turn.
4. **Few-Shot Anchoring & Native Structured Outputs**: Pair formatting rules with 1–2 clean input/output examples to prevent Markdown table pipe/header drift, or use `responseMimeType: "application/json"` / `response_schema` for machine-readable pipelines.
5. **Surgical Agentic Guardrails**: List assumptions first, restrict off-limit files, and specify exact verification commands (unit tests, typecheck, linter) to prevent scope creep and false state claims.

### What Fails or Causes Drift
- **Default Conversational Bias**: Assistant fine-tuning biases outputs toward helpfulness/chattiness (*"Sure, here is…"*, trailing *"Let me know if…"*) unless overridden by token-starter mandates.
- **Attention Drift & Mid-Prompt Burial**: Critical rules buried in the middle of long prompts suffer attention degradation.
- **Markdown Structural Collapse**: Uneven table pipes, missing header hyphens, omitted blank lines before lists, or unwanted wrapping in ` ```markdown ` fences (especially on 2,000+ line outputs).
- **Vague Modifiers & Conflicting Constraints**: Terms like *"concise"*, *"format nicely"*, or combining *"brief summary"* with *"exhaustive detail"*.

---

## 4. Post-Prose `NO_TOOL_CALL` Failure Mode

### Overview & Root Causes
The **Post-Prose `NO_TOOL_CALL` failure mode** occurs when Hydrogen emits conversational prose or a Markdown summary (often ending in a trailing colon or interactive cue) and then **terminates the turn** (`STOP`, `NO_TOOL_CALL`, or `tool_calls: []`) without emitting the expected `functionCall`. It spikes after **thinking blocks** (`high`/`xhigh`), **context compactions**, **checkpoints**, or **long-horizon loops**.
- **Model-Level**: Stop-boundary degradation after thinking + Markdown summary; prose over-indexation; text-simulation of tool calls (`<tool_call>`, `exec(...)` in prompts); thought-buffer timeouts at `high`/`xhigh`.
- **API / SDK / History**: Missing/stripped `thought_signature` (see Section 2); malformed history replay (`tool_call` not followed by matching `tool` response ID); `v1` vs. `v1beta` mismatches.
- **Antigravity Environment**: Text-before-tool router bug (checking `if text_response` before `tool_calls`); MCP server timeouts/crashes; Git worktree parser crash (`cascade_manager.go` failing on `[extensions] worktreeConfig = true` or non-zero `repositoryformatversion`); massive unscoped `grep` (>1,000 results).

### Mitigations
1. **Prompt & Schema Hardening**: Enforce zero-text rules when a tool is required; invoke interactive UI tools in a standalone step with empty text (`""`); strip textual pseudo-code tool examples; flatten tool schemas.
2. **API & Configuration**: Use `types.FunctionCallingConfig(mode=types.Mode.ANY, allowed_function_names=[...])` when a tool call is mandatory; preserve **entire** model candidate objects (`thought_signature`) verbatim; target `v1beta`.
3. **Deterministic Harness Guardrails**:
   - *`afterModel` Recovery Hook*: Catch `NO_TOOL_CALL` when incomplete, inject a recovery nudge (*"Continue: You must call the next tool to proceed. Do not reply with plain text."*), and re-invoke (capped at e.g. 2 nudges).
   - *Router Precedence*: Always evaluate `tool_calls` / `functionCall` parts **before** plain text strings.
4. **Antigravity Troubleshooting**: Ensure `[core] repositoryformatversion = 0` and remove `worktreeConfig = true` in `.git/config`; exclude `node_modules/`/`dist/`/lockfiles; step down reasoning tier if hitting thought-buffer timeouts; inspect `~/Library/Application Support/Antigravity/logs/`.

---

## 5. Antigravity Harness & Claude Code Comparison

### Harness-Level Differences
| Dimension | Claude Code | Google Antigravity |
| :--- | :--- | :--- |
| **Core Paradigm** | Terminal-first CLI (`claude`), optimized for headless execution, CI/CD, cron jobs, and POSIX loops. | Agent-first IDE (VS Code fork) + Go-based CLI (`agy`), with multi-model routing (Gemini 3/4, Claude, GPT). |
| **Orchestration** | Single heavy-duty orchestrator spawning scoped, isolated-context subagents via the `Task` tool. | Orchestrator-Worker swarms via Mission Control & `/swarm` (16+ parallel subagents in isolated workspaces) + native Chromium/CDP subagent for visual UI testing. |
| **Skills (`SKILL.md`)** | Loaded via `CLAUDE.md` / markdown vaults with progressive disclosure on trigger. | Stored in `.agents/skills/` or `~/.gemini/config/skills/` with `SKILL.md` frontmatter and `define_subagent` / `invoke_subagent` primitives. |
| **Hooks** | Configured in `.claude/settings.json` / `~/.claude/settings.json`; broad lifecycle (`SessionStart`, `PreToolUse`, `PostToolUse`, etc.). | Configured in `.agents/hooks.json` / `~/.gemini/config/hooks.json`; Go-based runtime evaluates exact verbatim tool-name matchers (`read_file`, `write_file`, `edit_file`) sequentially via `stdin`. |

### Antigravity Compaction, Sandboxing & Controls
- **Hardcoded Compaction Clamp**: Despite 1M+ model windows, Antigravity binaries enforce an automatic background compaction threshold clamp at **256,000 tokens** (`0x3E800`) in `cortex/utils/utils.GetCheckpointConfig` (observed triggering proactively between **~135k and ~276k tokens**, commonly **200k–250k**). Rules budgets are capped at **20k tokens**.
- **ADK Dual Compaction & Sandboxing**:
  - `EventsCompactionConfig` (Google ADK `google.adk.apps.app.App`): Non-destructively summarizes older session events via `LlmEventSummarizer` using `compaction_interval`, `overlap_size`, `token_threshold`, and `event_retention_size`.
  - **OS Sandboxing**: Antigravity isolates terminal/subagent execution natively without VMs/Docker using `nsjail` (Linux kernel namespaces), `sandbox-exec` (macOS Seatbelt/SBPL), and `AppContainer` (Windows).
- **What Gets Preserved vs. Pruned**:
  - **Preserved**: `system_instruction` (untouched at Token 0), `AGENTS.md` (re-injected every turn), and the most recent conversation tail.
  - **Pruned / Lossy**: Early-to-mid raw tool outputs (replaced by semantic summaries, risking loss of exact line numbers/error codes) and activated `SKILL.md` bodies (recommended under **4,000–5,000 tokens**; platform re-attachment blocks are often capped at **~10,000 chars / ~2,500 tokens**).
- **CLI & IDE Controls (`agy` & Desktop v2.24.0+)**: `/context` (usage panel + checkpoint buffer), `/compact` (manual checkpoint), `/rewind` (roll back pre-compaction).
- **Unverified / Status**: `"antigravity.compaction.mode": "manual"` remains a **feature request** (not a shipped `settings.json` toggle; use `/compact` or `context_compaction` SDK hooks). Exact retention window size in `GetCheckpointConfig` is `Unknown`.
