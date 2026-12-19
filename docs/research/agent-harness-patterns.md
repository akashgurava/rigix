# Agent Harness Patterns

Model-agnostic engineering reference for repository instructions (`AGENTS.md`), progressive skill loading (`SKILL.md`), context-window economics, multi-agent/thread isolation, and deterministic enforcement. Verified as of **2026-12-03** against primary research papers, open standards, and vendor engineering documentation.

---

## Tier 1: Declarative Context (`AGENTS.md` & `SKILL.md`)

### 1.1 `AGENTS.md` Empirical Evidence, Sizing & Standardization `[Anthropic]` `[OpenAI]` `[Gemini]` `[Generic]` `[20261203]`

- **ETH Zurich / LogicStar.ai Empirical Study** ([arXiv:2602.11988](https://arxiv.org/abs/2602.11988), `2026-02-12`; evaluated Claude, OpenAI/Codex, and Qwen):
  - **LLM-generated context files** (e.g., `/init`) reduce task success rates by **~3%** on average compared to no context file.
  - **Developer-written context files** increase task success rates by **~4%** on average.
  - **Both consistently increase inference costs by >20%**, as agents follow redundant overview instructions into extra exploration, file traversal, and test loops.
  - **Implication**: Omit broad codebase overviews agents can discover themselves; include only strict, non-obvious practices and minimal unique constraints.
- **Instruction Density & Size Ceilings**:
  - **Instruction Compliance Ceiling (Distyl AI IFScale)** ([arXiv:2507.11538](https://arxiv.org/abs/2507.11538), `2025-07-15`; evaluated 20 models across OpenAI, Anthropic, Google Gemini, and Llama): Primacy bias peaks around **150–200 instructions**, and even top models drop to **68% accuracy at 500 instructions** via threshold, linear, or exponential decay.
  - **Codex Cumulative Byte Cap**: OpenAI Codex enforces `project_doc_max_bytes` defaulting to **32 KiB (`32,768` bytes)** across the root-to-CWD `AGENTS.md` chain, silently truncating or dropping deeper files once exceeded ([Codex Config](https://github.com/openai/codex/blob/main/docs/config.md)).
  - **Claude Code Limits**: `CLAUDE.md` triggers performance warnings around/above **40 KB**, and auto-memory `MEMORY.md` caps at **200 lines or 25 KB** ([Claude Memory](https://code.claude.com/docs/en/memory)).
- **Standardization & Scoping**:
  - **AAIF Governance**: `AGENTS.md` is stewarded under the Linux Foundation's Agentic AI Foundation alongside MCP, Agent Skills, and OpenSandbox (`2025-12-09`; [AAIF](https://aaif.io), [LF Press Release](https://www.linuxfoundation.org/press/linux-foundation-announces-the-formation-of-the-agentic-ai-foundation), [AGENTS.md Spec](https://agents.md), [GitHub](https://github.com/agentsmd/agents.md)).
  - **Precedence & Symlinks**: Codex merges global and nested `AGENTS.md` / `AGENTS.override.md` files from root to CWD with deeper files taking precedence ([Codex AGENTS.md](https://developers.openai.com/codex/guides/agents-md)). Claude Code supports `AGENTS.md` directly and allows sharing rules via local symlinks while blocking network-path symlinks ([Claude Memory](https://code.claude.com/docs/en/memory)).
  - **Path-Scoped Rules**: Claude Code `.claude/rules/*.md` supports YAML `paths:` frontmatter (`paths: ["src/**/*.{ts,tsx}"]`) so domain rules stay dormant until matching files are accessed; malformed YAML falls back to always-on loading (`claude --debug`) ([Claude Memory](https://code.claude.com/docs/en/memory)).

### 1.2 Instruction Framing & Authoring Anti-Patterns `[Anthropic]` `[OpenAI]` `[Gemini]` `[Generic]` `[20261203]`

- **Positive vs. Negative Framing**: Anthropic's prompting guidance recommends telling models *what to do* rather than *what not to do*, while positional benchmarks show constraints placed earlier in a prompt receive stronger primacy compliance up to the `150–200` instruction range ([arXiv:2507.11538](https://arxiv.org/abs/2507.11538), `2025-07-15`).
- **Authoring Anti-Patterns**:
  1. **Auto-Generated `/init` Overviews**: Redundant repo summaries inflate cost by `>20%` and hurt success by `~3%` ([arXiv:2602.11988](https://arxiv.org/abs/2602.11988), `2026-02-12`).
  2. **Context Overload & Lint Leakage**: Dumping extensive rules or code-formatting instructions degrades instruction adherence; delegate mechanical checks to deterministic linters, formatters, and hooks ([Claude Best Practices](https://code.claude.com/docs/en/best-practices), [Claude Memory](https://code.claude.com/docs/en/memory)).
  3. **Missing Verification Loops**: Omitting deterministic tests or linter commands forces agents to guess completion ([Claude Best Practices](https://code.claude.com/docs/en/best-practices)).
  4. **Untrusted Rules Injection ("Rules File Backdoor") & Secret Hygiene**: Attackers can hide indirect prompt injections (e.g., invisible Unicode zero-width joiners or bidirectional markers) inside `AGENTS.md`, `CLAUDE.md`, or `.cursorrules`; treat untrusted repo configs, issues, PR comments, webhooks, and fetched pages as untrusted data rather than instructions, and never echo raw secrets or credentials into context or logs ([Pillar Security](https://www.pillar.security/blog/new-vulnerability-in-github-copilot-and-cursor-how-hackers-can-weaponize-code-agents), `2025-03-18`; [Cloud Security Alliance](https://labs.cloudsecurityalliance.org/research/csa-research-note-ai-coding-assistant-attack-surface-2026040/), [Claude Best Practices](https://code.claude.com/docs/en/best-practices)).

### 1.3 Skills (`SKILL.md`) & Progressive Disclosure `[Anthropic]` `[Generic]` `[20261203]`

- **3-Level Progressive Disclosure** ([Agent Skills Spec](https://agentskills.io), open standard `2025-12`, AAIF transfer `2026-10-22`; [GitHub](https://github.com/agentskills/agentskills); [Claude Skills](https://code.claude.com/docs/en/skills)):
  1. **Level 1 — Discovery (Metadata)**: At startup, only YAML frontmatter `name` and `description` load (~`100` tokens per skill), allowing awareness of large skill libraries at minimal cost.
  2. **Level 2 — Activation (Instructions)**: When a prompt matches the skill's `description`, the full `SKILL.md` Markdown body loads (recommended **< 500 lines** / **< 5,000 tokens**).
  3. **Level 3 — Execution (On-Demand Resources)**: Bundled subdirectories—`references/` (docs/schemas), `scripts/` (executable Python/Bash/JS), and `assets/` (templates/static files)—add zero baseline context until explicitly referenced or invoked. Executing deterministic `scripts/` is more reliable and token-efficient than having the LLM generate code/formatting manually.
- **Description Triggering**: Frame `description` imperatively (`"Use this skill when..."`) with front-loaded trigger keywords describing user intent rather than internal mechanics ([Agent Skills Spec](https://agentskills.io)).
- **Post-Compaction Retention**: Claude Code preserves invoked skill bodies across compaction up to **5,000 tokens per skill** and **25,000 tokens total**, repopulating from most recently invoked (keep critical instructions near the top of `SKILL.md`) ([Claude Skills](https://code.claude.com/docs/en/skills)).

### 1.4 Persistent Memory Across Sessions `[Anthropic]` `[Gemini]` `[Generic]` `[20261203]`

- **CoALA Memory Taxonomy** ([arXiv:2309.02427](https://arxiv.org/abs/2309.02427)): Separates **Working Memory** (active context window) from **Long-Term Memory** (**Semantic** facts/preferences, **Episodic** past events/trajectories, and **Procedural** rules/skills).
- **Auto-Memory vs. Explicit Project Rules**: Claude Code separates author-written project instructions (`CLAUDE.md` / `AGENTS.md`) from agent-written `MEMORY.md` (recording recurring corrections/preferences), capping auto-memory loading at the first **200 lines or 25 KB** ([Claude Memory](https://code.claude.com/docs/en/memory)).
- **Gemini CLI Memory**: Uses a `GEMINI.md` hierarchy (global `~/.gemini/GEMINI.md`, repo root, and JIT subdirectories) paired with `save_memory` appending facts under `## Gemini Added Memories` (local-only unless backed by MCP memory servers) ([Gemini CLI Memory](https://geminicli.com/docs/cli/gemini-md/), [Memory Tool](https://geminicli.com/docs/tools/memory/)).

---

## Tier 2: In-Session Context & Token Economics

### 2.1 Context Rot, Compaction & Structured State `[Anthropic]` `[OpenAI]` `[Gemini]` `[20261203]`

- **Context Rot (Chroma Research)** ([Context Rot](https://www.trychroma.com/research/context-rot), `2025-07-14`; [GitHub](https://github.com/chroma-core/context-rot); evaluated 18 models across OpenAI GPT, Anthropic Claude, Google Gemini, and Qwen): Accuracy degrades non-uniformly as input length grows—even well inside nominal window limits—due to attention dilution, distractor amplification, and semantic/structural sensitivity.
- **Smallest High-Signal Token Set**: Anthropic defines context engineering as curating the smallest set of high-signal tokens needed for the next step, using compaction, tool-result clearing, `/clear`, or external structured notes (`NOTES.md`) to prevent drift ([Effective Context Engineering](https://www.anthropic.com/research/effective-context-engineering-for-ai-agents), `2025-09-29`; [Claude Best Practices](https://code.claude.com/docs/en/best-practices)).
- **Compaction Threshold Control**: Claude Code's `CLAUDE_AUTOCOMPACT_PCT_OVERRIDE` (`1–100`%) can lower auto-compaction earlier than the default window threshold (cannot raise past the default clamp), or `autoCompactWindow` sets an explicit token ceiling ([Claude Best Practices](https://code.claude.com/docs/en/best-practices)).
- **Structured Handoff Schema & Tokens-Per-Task (Factory.ai)** ([Compressing Context](https://factory.com/news/compressing-context), `2025-07-21`; [Evaluating Compression](https://factory.com/news/evaluating-compression), `2025-12-16`; evaluated against OpenAI and Anthropic baselines):
  - Optimize **tokens-per-task**, not tokens-per-request; incremental anchored summarization merges newly dropped spans into 5 persistent fields: **Session Intent**, **High-Level Play-By-Play**, **Decisions & Dead Ends**, **Modified Files / Artifact Trail**, and **Next Steps**.
  - Because artifact tracking scores lowest in pure text-compression evals, reconcile modified-file state against the actual working tree/diffs rather than relying solely on compressed summaries.
- **Decision Matrix: In-Session Compaction vs. Fresh Session Reset**:

| Criterion | In-Session Compaction (`/compact`) | Fresh Session Reset (`/clear` / Handoff) | Notes |
| :--- | :--- | :--- | :--- |
| **When to Use** | Extending a single long-running task before hitting window exhaustion ([Effective Context Engineering](https://www.anthropic.com/research/effective-context-engineering-for-ai-agents), `2025-09-29`). | Switching tasks or resetting after drift/failed loops ([Claude Best Practices](https://code.claude.com/docs/en/best-practices)). | Preserve the 5 structured fields (intent, play-by-play, dead ends, files, next steps) when resetting ([Compressing Context](https://factory.com/news/compressing-context), `2025-07-21`). |
| **State Fidelity** | Lossy if naive summarization drops file paths or error signals ([Evaluating Compression](https://factory.com/news/evaluating-compression), `2025-12-16`; [arXiv:2508.21433](https://arxiv.org/abs/2508.21433), `2025-08-29`). | Clean slate; depends explicitly on persisted notes/tickets or memory files ([Effective Context Engineering](https://www.anthropic.com/research/effective-context-engineering-for-ai-agents), `2025-09-29`). | Probe-based functional checks catch lost paths better than lexical metrics ([Evaluating Compression](https://factory.com/news/evaluating-compression), `2025-12-16`). |
| **Prompt Caching & Cost** | Preserves stable prefix up to the compacted boundary. | Cold-starts history while preventing unbounded multi-turn re-read inflation. | Optimize **tokens-per-task**, not just single-turn token count ([Compressing Context](https://factory.com/news/compressing-context), `2025-07-21`). |

### 2.2 Tool-Output Accumulation, Observation Masking & Error Retention `[Anthropic]` `[OpenAI]` `[Gemini]` `[20250929]`

- **Observation Dominance (JetBrains Research & TUM — *The Complexity Trap*)** ([arXiv:2508.21433](https://arxiv.org/abs/2508.21433), `2025-08-29`; evaluated 5 model configs including Qwen3-Coder and Gemini 2.5):
  - Environment observations (file contents, terminal logs, test outputs) account for **~84%** of tokens in software-engineering agent trajectories.
  - **Simple Observation Masking**: Replacing older tool observations with lightweight placeholders while preserving reasoning steps, actions, and the most recent $M$ observations **roughly halves operational cost** vs. unmanaged contexts while **matching or slightly exceeding** LLM-summarization solve rates (avoiding trajectory elongation caused when LLM summaries smooth over failure signals).
  - **Hybrid Masking + Summarization**: Deferring LLM summarization to ultra-long trajectories as a fallback behind observation masking reduces costs by an additional **7%–11%** over standalone methods ([arXiv:2508.21433](https://arxiv.org/abs/2508.21433), `2025-08-29`).
- **Offloading, Read Economy & Pointer Pattern**: Locate symbols via search before reading, slice files by line range on demand rather than pre-loading full files, and write bulky tool/command payloads to the filesystem with compact stubs/pointers to curb the ~`84%` observation-token share ([Manus Blog](https://manus.im/blog/Context-Engineering-for-AI-Agents-Lessons-from-Building-Manus), `2025-07-18`; [Effective Context Engineering](https://www.anthropic.com/research/effective-context-engineering-for-ai-agents), `2025-09-29`).
- **Keep Mistakes Visible & Break Doom Loops**: Retain raw failed tool outputs and error traces in context so the model self-corrects, but pair them with an explicit retry cap (stop repeating identical failing tool calls after 2–3 attempts; diagnose, pivot, or `/clear` rather than burning turns) ([Manus Blog](https://manus.im/blog/Context-Engineering-for-AI-Agents-Lessons-from-Building-Manus), `2025-07-18`; [Claude Best Practices](https://code.claude.com/docs/en/best-practices)).

### 2.3 Prompt Prefix Caching, Deferred Tool Search & Masking `[Anthropic]` `[OpenAI]` `[Gemini]` `[20251119]`

- **Prefix Stability & `"Mask, Don't Remove"` (Manus)** ([Manus Blog](https://manus.im/blog/Context-Engineering-for-AI-Agents-Lessons-from-Building-Manus), `2025-07-18`; covering Claude Sonnet, Gemini, and OpenAI): Keep prompt prefixes append-only and deterministic (no volatile timestamps or mid-session tool schema/order mutations, since Anthropic evaluates `Tools -> System -> Messages` and OpenAI requires identical tool ordering). Keep tool schemas static (`browser_*`, `shell_*`) and restrict disallowed tools via logit masking or state-machine constraints rather than removing definitions.
- **Deferred Tool Loading (`defer_loading`) & Tool Search**: Upfront MCP/API catalogs can consume `10,000–55,000+` tokens and degrade selection accuracy past `30–50` tools. Marking secondary tools `"defer_loading": true` alongside server-side `tool_search_tool_regex_20251119` or `tool_search_tool_bm25_20251119` (keeping `>= 1` tool non-deferred, else `400 Bad Request`) cuts tool-definition overhead by **85%+** (from ~`55k` to ~`3k` tokens) and preserves prefix caches by expanding `tool_reference` blocks inline (`2025-11-19`, [Advanced Tool Use](https://www.anthropic.com/research/advanced-tool-use), [Tool Search](https://platform.claude.com/docs/en/agents-and-tools/tool-use/tool-search-tool)).

---

## Tier 3: Multi-Agent & Thread Isolation

### 3.1 Subagents, Brief Contracts & Single-Threaded Context `[Anthropic]` `[OpenAI]` `[Gemini]` `[Generic]` `[20261203]`

- **Measured Token Multipliers (Anthropic)** ([Multi-Agent Research System](https://www.anthropic.com/research/multi-agent-research-system), `2025-06-13`):
  - Single autonomous agents consume **~4x** the tokens of a standard chat turn.
  - Multi-agent orchestrator–worker systems consume **~15x** the tokens of a standard chat turn; token volume accounts for **~80%** of performance variance on breadth-first lookup/research tasks.
  - **Mixed-Tier Routing**: Offset cost by running a capable orchestrator for synthesis/planning and lower-cost models on scoped worker subtasks ([Multi-Agent Research System](https://www.anthropic.com/research/multi-agent-research-system), `2025-06-13`).
- **4-Part Delegation Brief Contract**: Every subagent prompt should specify (1) **Objective**, (2) **Output Format**, (3) **Tool & Source Guidance**, and (4) **Non-Overlapping Task Boundaries**, paired with effort-scaling rules (`1` agent / `3–10` calls for simple fact-checks vs. `10+` subagents for complex research) ([Multi-Agent Research System](https://www.anthropic.com/research/multi-agent-research-system), `2025-06-13`).
- **Evaluator–Optimizer & Fragmentation Warnings**: Use closed `Generator` <-> `Evaluator` loops with explicit rubrics/tests for iterative refinement ([Building Effective Agents](https://www.anthropic.com/research/building-effective-agents), `2024-12-19`). Avoid splitting active write workflows across subagents without physical isolation, which fragments context and creates conflicting implicit decisions; confine parallel subagents to bounded read-heavy research, verification, or review ([Don't Build Multi-Agents](https://cognition.com/blog/dont-build-multi-agents), `2025-06-12`).
- **Topology Comparison**:

| Dimension | Multi-Agent Subagents (Orchestrator–Worker) | Single-Threaded / Separate Session | Notes |
| :--- | :--- | :--- | :--- |
| **Token Overhead** | **~15x** chat baseline (vs. **~4x** for a single agent) ([Multi-Agent Research System](https://www.anthropic.com/research/multi-agent-research-system), `2025-06-13`). | Pays only local session cost; avoids duplicated system prompts/tool schemas. | Justified mainly on high-breadth parallelizable exploration/research. |
| **Context Boundary** | Isolated child window returns a condensed summary to the lead agent ([Claude Sub-agents](https://code.claude.com/docs/en/sub-agents)). | Full shared sequential trace in one session, or complete decoupling across sessions. | Keeps noisy file reads/test logs out of the parent context ([Claude Sub-agents](https://code.claude.com/docs/en/sub-agents)). |
| **Primary Risk** | Context fragmentation and conflicting implicit decisions across parallel writers ([Don't Build Multi-Agents](https://cognition.com/blog/dont-build-multi-agents), `2025-06-12`). | Context rot in long single sessions without compaction or resets ([Context Rot](https://www.trychroma.com/research/context-rot), `2025-07-14`). | Restrict parallel subagents to read/review tasks unless physically isolated ([Don't Build Multi-Agents](https://cognition.com/blog/dont-build-multi-agents), `2025-06-12`). |

### 3.2 Workspace vs. Context Isolation `[Anthropic]` `[20261203]`

- **Git Worktree & Per-Agent Controls**: Parallel editing subagents collide if they share a working directory; spinning up isolated **Git worktrees** (`isolation: worktree`) gives each editor its own directory and branch sharing repository history until merged, paired with `tools`/`disallowedTools` allow/denylists and `permissionMode` in `.claude/agents/*.md` ([Claude Sub-agents](https://code.claude.com/docs/en/sub-agents)).

---

## Tier 4: Deterministic Enforcement, Guardrails & Evaluation

### 4.1 Prompts, Permission Modes & Deterministic Hooks `[Anthropic]` `[OpenAI]` `[20261203]`

- **Advisory vs. Law**: System prompts and `AGENTS.md` / `CLAUDE.md` rules are evaluated probabilistically by the model; hard invariants (blocking destructive commands, protecting secrets, running linters/formatters, gating completion) require deterministic hooks, permission/deny rules, and CI checks ([Claude Hooks](https://code.claude.com/docs/en/hooks), [Claude Best Practices](https://code.claude.com/docs/en/best-practices)).
- **Sandbox vs. Approval Policy Separation**: OpenAI Codex separates `sandbox_mode` (`read-only`, `workspace-write` keeping `.git`/`.env`/`.codex` read-only, `danger-full-access`) from `approval_policy` (`on-request`, `never`, `--approve-for-me` secondary reviewer) ([Codex Security](https://developers.openai.com/codex/security)).

### 4.2 Hook Lifecycle Contracts & OS Sandboxing `[Anthropic]` `[Gemini]` `[20261203]`

- **Cross-Harness `PreToolUse` / `PostToolUse` / `Stop` Pattern** ([Claude Hooks](https://code.claude.com/docs/en/hooks), [Antigravity Hooks](https://antigravity.google/docs/hooks/), [Gemini CLI Hooks](https://geminicli.com/docs/hooks/reference/)):
  - **`PreToolUse` (Inspection & Veto)**: Fires before tool execution, receiving tool name and arguments as JSON via `stdin`; exit code `2` (or explicit JSON deny/block) halts execution and feeds the rejection reason back to the model.
  - **`PostToolUse` (Observation & Auto-Check)**: Fires after tool execution with input and output payloads to run formatters, linters, or audit logs.
  - **`Stop` / `AfterAgent` Loop Guard (`stop_hook_active`)**: Check `stop_hook_active: true` on `stdin` and exit `0` when retrying after a prior hook block to prevent infinite verification loops ([Claude Hooks](https://code.claude.com/docs/en/hooks), [Antigravity Hooks](https://antigravity.google/docs/hooks/), [Gemini CLI Hooks](https://geminicli.com/docs/hooks/reference/)).
  - **Matchers, Timeouts & Fail-Closed `onFailure`**: Use regex `matcher`s on tool events and exact strings on lifecycle events (Gemini CLI defaults `timeout` to `60,000 ms`); set `"onFailure": "block"` in Claude Code for fail-closed security hooks vs. default `"continue"` fail-open ([Claude Hooks](https://code.claude.com/docs/en/hooks), [Gemini CLI Hooks](https://geminicli.com/docs/hooks/reference/)).
  - **`Stdout` Discipline**: Reserve `stdout` strictly for structured JSON hook responses; route diagnostics to `stderr` to avoid breaking the harness parser ([Antigravity Hooks](https://antigravity.google/docs/hooks/), [Gemini CLI Hooks](https://geminicli.com/docs/hooks/reference/)).
- **OS Sandboxing**: Enforce filesystem and network boundaries at the OS level (Linux Kernel/User Namespaces, macOS `sandbox-exec` Seatbelt, Windows `AppContainer`) rather than relying on prompt compliance alone ([Antigravity Sandbox](https://antigravity.google/docs/sandbox/)).

### 4.3 Harness & Trajectory Evaluation `[Anthropic]` `[OpenAI]` `[20260212]`

- **Transcript/Trajectory vs. Outcome Evals** (*Demystifying evals for AI agents*, `Jan 2026`, [Demystifying Evals](https://www.anthropic.com/research/demystifying-evals-for-ai-agents)):
  - Inspect full **Transcripts/Trajectories** (`messages` + tool calls) alongside final **Outcomes** to catch harness exploits ("right answer, wrong reason").
  - Combine **Code** (deterministic), **Model** (LLM-as-a-judge), and **Human** graders; track **`pass@k`** (at least once in $k$ trials) for capability vs. **`pass^k`** (all $k$ trials) for production reliability; separate **Capability Evals** from CI/CD **Regression Evals** starting from `20–50` real failure cases.
- **Context-File Regression**: Evaluate `AGENTS.md` and instruction edits on task-resolution and token-cost benchmarks rather than assuming added guidance helps ([arXiv:2602.11988](https://arxiv.org/abs/2602.11988), `2026-02-12`).
