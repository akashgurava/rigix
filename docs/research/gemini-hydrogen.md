# Gemini 4 Hydrogen & Antigravity Research

Comprehensive findings on Gemini 4 Hydrogen conversation tone, differences with Claude / Claude Code, and ideal prompt engineering.

---

## 1. Conversation Tone & Response Formatting

### What Works Reliably
1. **System Instructions as the Persistent Behavioral Layer**: Place persona, tone, verbosity, and formatting rules in `system_instruction` / `systemInstruction` (or `AGENTS.md` at the top of context) to decouple global rules from dynamic user turns and preserve multi-turn consistency. Google's 4-part framework (**Persona, Task, Context, Format**) stabilizes tone and output layout.
2. **Positive Constraints & "Token-Starter" Mandates**: Frame rules affirmatively by stating *what* to do and *how* to begin (e.g., *"Begin your response immediately with the first findings heading"* or *"The very first character of your output must be `|`"*). Token-starter mandates reliably prevent conversational preambles.
3. **Modular Delimiters & End-of-Turn `<CONSTRAINTS>` Blocks**: Use clear Markdown headings (`# Role`, `# Constraints`, `# Output Format`) or XML tags (`<format>`, `<CONSTRAINTS>`) to compartmentalize rules. Place context/data first and put final task + hard rules in a `<CONSTRAINTS>` block at the end of the user turn rather than burying them mid-prompt.
4. **Few-Shot Anchoring**: Pair formatting rules with 1–2 clean input/output examples to eliminate Markdown table pipe/header drift and style variance.
5. **Native Structured Outputs**: For machine-readable pipelines, use `responseMimeType: "application/json"` / `response_schema` to guarantee syntactical compliance at the decoding level without conversational bleed.
6. **Thinking-Level Verbosity Control (`LOW`, `MEDIUM`, `HIGH`, `XHIGH`)**: Verbosity and token count scale with `thinking_level`. Use `LOW`/`MEDIUM` for terse, low-latency responses and `HIGH` (default) for balanced execution.
7. **Lean Positive System Prompts + User-Tier Boundaries**: Keep shared system prompts positive and lean (shared prefixes of 4,096+ tokens trigger implicit/durable caching), and place dynamic/negative operational boundaries in the user tier.
8. **Surgical Agentic Guardrails**: List assumptions first, restrict off-limit files, and specify exact verification commands to keep edits and summaries concise and grounded.

### What Fails or Causes Drift
1. **Negative Constraints Alone ("Do not…")**: Telling the model only what *not* to do activates the forbidden concepts in token prediction and drifts under tight execution loops or high-reasoning tasks (e.g., still emitting greetings, bullet lists, or jargon).
2. **Default Conversational Bias**: Assistant fine-tuning biases outputs toward helpfulness/chattiness (*"Sure, here is…"*, trailing *"Let me know if…"*) unless overridden by strict positive/structural framing and token-starter mandates.
3. **Attention Drift & Mid-Prompt Burial**: Critical formatting rules buried in the middle of long, dense prompts suffer attention degradation.
4. **Markdown / CommonMark Structural Collapse & Wrapping**: Uneven table pipes, missing header hyphens, omitted blank lines before lists/blockquotes after colons, or unwanted wrapping in ` ```markdown ` fences. Very long responses (~2,000+ lines) can also degrade delimiter tracking.
5. **`XHIGH` Thinking Verbosity**: Using `XHIGH` thinking in Gemini 4 Hydrogen produces very verbose outputs due to deep internal reasoning token generation.
6. **Edge-Case Multimodal Refusals**: Certain edge-case multimodal inputs can occasionally trigger false-positive safety refusals.
7. **Vague Single-Word Modifiers & Subjective Triggers**: Terms like *"concise"*, *"casual"*, *"format nicely"*, or *"when X is ambiguous"* cause inconsistent guessing.
8. **Conflicting Constraints**: Combining contradictory goals in the same prompt (e.g., *"brief summary"* alongside *"exhaustive detail"*).

---

## 2. Gemini 4 / Antigravity vs. Claude / Claude Code

### Model-Level Differences

#### A. Instruction Following & Agentic Coding
- **Claude (Strict Constraint Adherence & Terminal Coding)**: Holds a slight edge on aggregate agentic coding benchmarks (*SWE-bench Pro*, *BenchLM*, *Terminal-Bench*, computer-use suites; e.g., Claude ~93 vs. Gemini 4 Neon ~91 on BenchLM). Favors methodical planning, respects negative constraints literally (e.g., *"do not alter existing mock files"*), and rarely glosses over complex multi-file logic.
- **Gemini 4 (Repo-Wide Sweeps & Throughput)**: *Carbon*, *Neon*, and *Hydrogen* close the gap or lead on broad repository bug-fixing sweeps (*SWE-sweep*) and process automation (*AutomationBench-AA*), leveraging 1M+ token context windows and fewer redundant file reads.
- **Cost-Performance Economics**: Gemini 4 *Hydrogen* ($1.50/M input tokens) and *Neon* are 2.5x–4x cheaper than flagship Claude tiers (*Fable 5.2*, *Opus 5.5*), making Gemini ideal for high-volume automation while reserving frontier planners for logic-dense refactors.

#### B. Tool Calling & Execution Reliability
- **Claude**: Strict JSON schema adherence (fewer typing/argument hallucinations on nested objects and optional parameters), interleaved thinking for graceful error recovery, *Strict Tool Use* configurations, and deep MCP integration.
- **Gemini 4**: Excels at single-shot and parallel function calling and high-volume automation. Gemini 4 *Hydrogen* and *Neon* natively handle empty search returns and failed tool calls without fabricating claims or looping infinitely.

#### C. Context Window Attention, NIAH, & Instruction Placement
- **Attention & Context Rot**: Gemini offers 1M–2M+ token windows with a flatter raw retrieval curve on single-needle NIAH, though multiple needles or semantically similar distractors still degrade recall (*Context Rot*). Claude (200K–1M+ tokens) excels at synthesizing multi-step logic across needles, though it is sensitive to semantic distractors and mid-context rot at megatoken scales.
- **Bookending & Token-0 Caching**: Both families exhibit primacy and recency bias ("sandwich" critical rules at top and bottom). In Gemini 4, **static instructions, rules, catalogs, and tool schemas must start at Token 0 and remain immutable** to hit implicit prefix caching (up to 95% input discount), pushing all dynamic variables to the end. Bloated or contradictory system prompts cause "thinking bloat" in Gemini 4 as it burns reasoning tokens reconciling rules.

#### D. Multi-Step Reasoning: Planning vs. Execution
- **Claude**: Uses adaptive/extended thinking to decompose dependency hierarchies before acting; syntactically precise with minimal filler, though strict safety alignments can trigger false-positive refusals in exploratory workflows.
- **Gemini 4**: Exposes configurable thinking effort (`low`, `medium`, `high`, `xhigh`) to trade off depth vs. latency, completes end-to-end tasks in fewer steps, and ingests massive multimodal/codebase context in one pass.

### Harness-Level Differences (Antigravity vs. Claude Code)
| Dimension | Claude Code | Google Antigravity |
| :--- | :--- | :--- |
| **Core Paradigm** | Terminal-first CLI (`claude`), optimized for headless execution, CI/CD, cron jobs, and Docker/POSIX loops. | Agent-first IDE (VS Code fork) + Go-based CLI (`agy`), with multi-model routing (Gemini 3/4, Claude, GPT). |
| **Orchestration** | Single heavy-duty orchestrator spawning scoped, isolated-context subagents via the `Task` tool. | Orchestrator-Worker swarms via Mission Control & `/swarm` (16+ parallel subagents in isolated workspaces) + native Chromium/CDP subagent for visual UI testing. |
| **Skills (`SKILL.md`)** | Loaded via `CLAUDE.md` / markdown vaults with progressive disclosure on trigger. | Stored in `.agents/skills/` or `~/.gemini/config/skills/` with `SKILL.md` frontmatter, adding native `ask_question` UI widgets and `define_subagent` / `invoke_subagent` primitives. |
| **Hooks** | Configured in `.claude/settings.json` / `~/.claude/settings.json`; broad lifecycle (`SessionStart`, `PreToolUse`, `PostToolUse`, `UserPromptSubmit`, `SubagentStart`, `PreCompact`) with shell, HTTP, MCP, and LLM-eval handlers. | Configured in `.agents/hooks.json` / `~/.gemini/config/hooks.json`; Go-based runtime evaluates exact verbatim tool-name matchers (`read_file`, `write_file`, `edit_file`) sequentially and streams payloads via `stdin` to Bash/Node scripts for deterministic allow/deny firewalls. |

---

## 3. Ideal Prompts Breakdown for Gemini 4 Hydrogen

### Ideal Prompt Anatomy & Ordering (Static-to-Volatile)
Prompt ordering must satisfy both model attention/parsing and **Token-0 implicit caching**.

#### A. System / `AGENTS.md` / Prefix Layer (Static-First)
1. **Role / System Identity & Core Behavioral Constraints**: Persona, global rules, safety/style boundaries, and positive/negative rules prioritized near the top.
2. **Tool & Function Definitions**: Stable JSON schemas/declarations.
3. **Large Static Context / Codebase & Domain Reference**: Repository maps, coding standards, architecture docs, or reference files. In long-context prompts, place reference data *before* the final task/query and bridge with transitions like *"Based on the information above..."*.

#### B. User / Task Prompt Layer (Dynamic / Volatile-Last)
1. **Few-Shot Examples (Optional, 1–3 clean examples)**: Input/output pairs mirroring the exact target structure; show rationale *before* the answer.
2. **Scoped Context & File Inputs**: Relevant file paths and content wrapped in uniform delimiters (`<context>`, `<file path="...">`, or `### Context`).
3. **Measurable Objective / Task Definition**: Direct, explicit single-sentence or tightly scoped mandate—omit conversational politeness.
4. **Acceptance Criteria & Output Format**: Verifiable, testable definitions of "done" (state transitions, API/schema contracts, dependency limits, exact output format).
5. **Verification Check (Self-Correction Loop)**: Explicit test/lint/build command the agent must run and pass before returning.
6. **Volatile Runtime Metadata (Absolute End)**: Timestamps, turn counters, session/run IDs, active error logs, or current user query.

### Gemini 4 Hydrogen-Specific Mechanics
- **Unified Context & Long Decodes**: `gemini-4-hydrogen` has a **1,048,576-token unified input + output limit** (output includes internal thinking, function calls, and final text). Synchronous foreground decodes default to 65,536 tokens and extend up to 1M via SDK continuation tokens or `background=true`.
- **API & Legacy Parameter Changes**: Supported on `GenerateContent` and the **Interactions API** (`client.interactions.create`). Raise `max_output_tokens` (e.g., 32,768 or 65,536) so internal reasoning traces aren't truncated. Strip legacy `temperature`/`top_p` tweaks (ignored/rejected under native reasoning configs).
- **Multimodal & Native Office Docs**: Accepts text, audio, video, images, PDFs, plus native Microsoft Office (`.docx`, `.pptx`, `.xlsx`) and OpenDocument (`.odt`, `.odp`, `.ods`) files inline or from Cloud Storage.
- **`thinking_level` Mechanics**:
  - Four tiers: `low`, `medium`, `high` (**default**), `xhigh`. Legacy `minimal` and `thinking_budget` are **rejected**.
  - `low` / `medium`: Fast chat, syntax fixes, formatting, boilerplate, live UI prototyping.
  - `high` (Default): Daily coding, multi-file refactoring, unit tests, routine tool-use loops.
  - `xhigh`: Hard multi-step debugging, complex algorithmic design, deeply nested legacy refactoring (avoid on simple prompts—causes overthinking, token bloat, and latency).
  - Do not write prose CoT (*"think step-by-step very carefully"*); set `thinking_level` via config and give direct technical instructions.
- **Implicit Caching (No Explicit Caching)**:
  - Explicit caching (`cachedContents` / `caches.create`) is **unsupported** on Gemini 4 Hydrogen.
  - Automatic durable implicit caching activates for shared prefixes of **4,096+ tokens** (up to 95% input discount).
  - Evaluated sequentially from Token 0 (`Token 0 -> system_instruction -> tools -> contents`): any volatile variable or non-deterministic JSON key/array order near the top invalidates the cache. Multi-turn agent loops cache efficiently when appending ~2,050+ new tokens. Monitor `cached_content_token_count`.

### Coding Agent Failure Modes & Preventions
1. **Vague Spec / "Plausible First Draft" Trap** → Write senior-engineer technical briefs with immutable file paths, exact error/state contracts, and dependency limits.
2. **Prompt vs. `thinking_level` Conflict** → Control reasoning depth exclusively via `thinking_level`, raise `max_output_tokens`, and keep prompt text direct.
3. **Context Drift & "Task Shorthorting"** → Include a persistence directive (*"Continue until all acceptance criteria are met"*) and offload heavy docs into modular Agent Skills.
4. **Legacy SDK / Outdated API Hallucinations** → Ground the agent with explicit installed versions/SDKs, `llms.txt`, or Docs MCP servers.
5. **Scope Creep & Unsolicited Refactoring** → Restrict edits to targeted paths and forbid placeholder `// TODO`s.
6. **Missing Verification Loop / False State Claims** → Mandate a terminal verification step (unit tests, typecheck, linter) before completion.
7. **Broken Implicit Cache / Parameter Rejections** → Enforce static-to-volatile ordering, deterministic serialization, and strip legacy parameters (`temperature`, `top_p`, `minimal`, `thinking_budget`).
8. **Planner-Executor Bottleneck** → Pair a heavier planner (e.g., Gemini 4 Carbon/Argon) with **Gemini 4 Hydrogen (`high`)** as the fast execution engine for complex multi-file architectures.

---

## 4. `AGENTS.md` Best Practices & Architecture

### Empirical Metrics & Budgets
- **ETH Zurich / LogicStar.ai Study**: Auto-generated repository context files (e.g., `/init`) **reduce task success rates by ~2–3%** compared to no context file; human-curated files improve resolution by **~+4%** on average; both consistently **increase inference costs by >20%**. Trace analysis shows agents over-comply—following structural summaries and over-prescriptive rules too literally, causing excessive exploration and redundant test runs.
- **Length & Instruction-Count Thresholds**:
  - **Optimal Root Length**: **60–100 lines** (hard ceiling **150 lines**; compliance cliff at **300–500 lines**).
  - **Token Budget**: **500–2,000 tokens** (some platforms enforce a ~32 KiB parser cap).
  - **Instruction Ceiling**: Frontier LLMs degrade in instruction-following consistency past **150–200 total instructions**.
- **Loop Multiplier Effect**: In multi-step agent loops, every token in `AGENTS.md` is re-sent on every iteration, multiplying token cost across the entire execution history.

### Standardization, Hierarchy & Prompt Caching
- **Universal Standard (AAIF)**: `AGENTS.md` is governed under the Linux Foundation's Agentic AI Foundation as the portable repository instruction standard across Antigravity, Gemini CLI, T3 Code, Claude Code, Codex, Cursor, Windsurf, and Copilot. Maintain a single source of truth via symlinks (`CLAUDE.md -> AGENTS.md`).
- **T3 Code + Antigravity Integration**: Antigravity (`agy`) natively parses workspace `AGENTS.md`/`GEMINI.md` and global `~/.gemini/AGENTS.md`. T3 Code wraps unmodified ACP runtimes (including Antigravity), so `AGENTS.md`, `CLAUDE.md` symlinks, `.agents/hooks.json`, and MCP servers work seamlessly.
- **Hierarchy & Precedence**: Context flows from **System Prompts → Global (`~/.gemini/AGENTS.md`) → Root `AGENTS.md` → Nested/Local `AGENTS.md` (nearest wins) → 3-Layer Agent Skills (`SKILL.md`) → Retrieved Code/Tools**.
- **Token-0 Prefix Caching**: Keep static blocks (`AGENTS.md`, tool definitions, system prompts) **identical and positioned at Token 0** so Gemini 4's implicit KV cache (**4,096-token** floor, up to 95% discount) hits across turns. Never inject dynamic timestamps, shifting tool declarations, or volatile variables early in the prefix.

### Thin Index, Progressive Disclosure & Monorepo Scoping
- **Index / Map Pattern ("Just-in-Time, Not Just-in-Case")**: Keep root `AGENTS.md` as a minimal routing map (one-sentence project purpose, package manager, exact CLI build/test/lint commands, architectural boundaries, and **pointers to `docs/`** rather than copied snippets that go stale).
- **3-Layer Agent Skills (`SKILL.md`)**:
  1. **Layer 1 (Index / Frontmatter)**: Only `name` and tightly-scoped `description` stay in persistent context ("description engineering" drives accurate routing).
  2. **Layer 2 (Body / `SKILL.md`)**: Loaded dynamically only when a prompt matches the skill description.
  3. **Layer 3 (On-Demand Assets)**: `references/`, `scripts/`, `assets/` read/executed only when triggered.
- **Monorepo Nested Files**: Add lightweight subdirectory `AGENTS.md` files only when subprojects have genuinely distinct commands or rules; inherit root defaults without duplication. Use `.gitignore`d `AGENTS.local.md` for personal preferences.
- **Iterative Maintenance**: Start minimal, add rules only when an agent repeats a mistake, and prune rarely invoked rules based on token tracking.

### Framing Hierarchy & 3-Layer Enforcement Stack
- **Compliance Hierarchy (Highest → Lowest)**:
  1. **Prescriptive (Positive)**: *"Always use X"* — highest compliance by narrowing the search space.
  2. **Explanatory**: Stating *why* — helps reasoning models generalize.
  3. **Prohibitive (Negative)**: *"Do not X"* — triggers the Pink Elephant effect and goal conflict under task pressure.
  4. **Conditional**: *"If Y happens, avoid X"* — lowest compliance because conditions are dropped over long tool-call loops.
  - When a hard negative boundary is required, pair it with an explicit fallback action (*"Never edit `/legacy`. If a fix requires it, stop and ask."*) and backstop it with hooks/linters.
- **3-Layer Enforcement Stack ("Prompts are suggestions, hooks are laws")**:
  1. **Context & Guidance (`AGENTS.md`)**: Advisory; keep exact CLI commands, generated-code warnings, and architectural intent.
  2. **Tooling & Interception (Agent Hooks)**: Pre-tool-use, post-tool-use, and stop/completion hooks intercept JSON payloads via `stdin` to deterministically block forbidden actions (e.g., edits while a `.noedit` lock exists, `rm -rf`, prod config edits) and gate completion until tests/lint pass.
  3. **CI/CD & Repository Gates**: Linters (`dependency-cruiser`, Biome/ESLint, Ruff), typecheckers, and pre-commit hooks.

### Anti-Patterns to Eliminate
1. **Kitchen-Sink `AGENTS.md` (Context Rot)**: Dumping 400+ lines of wikis, glossaries, schemas, and style guides into root `AGENTS.md`.
2. **Auto-Generated Repo Summaries (`/init`)**: Redundant folder/framework summaries that agents can infer from the file tree (degrades success by 2–3%).
3. **Aspirational Prose**: Subjective advice (*"write clean, modular TypeScript"*, *"when X is ambiguous"*).
4. **Lint Leakage**: Appending prose rules for mechanical checks that belong in linters or hooks.
5. **Silent Completion / Missing Definition of Done**: Omitting exact terminal verification commands.
6. **Unbounded Command Output**: Running verbose commands (`git log`, full test dumps) without output caps.
7. **Stale Instructions & Untrusted Execution**: Outdated commands or running agents in untrusted cloned repos where `AGENTS.md` directives execute as policy.

---

## 5. Skills (`SKILL.md`)

### Context Loading & Lifecycle
- **Index Pointers in `AGENTS.md`**: Plain file pointers in `AGENTS.md` stay unread at startup and load only when an agent explicitly reads them for a task.
- **3-Layer Progressive Disclosure**:
  - **Before activation (Layer 1)**: Only `name` and `description` from YAML frontmatter persist across turns.
  - **On activation (Layer 2)**: When triggered and read, the full `SKILL.md` body enters the conversation's message history and **stays in context for the remainder of the conversation** (until context compaction or pruning).
  - **On-demand assets (Layer 3)**: `references/` and `assets/` are read only when execution reaches that step.
  - **Implication**: Keep `SKILL.md` concise so activated skills do not bloat subsequent turns; isolate heavy one-off tasks in subagents or separate threads when needed.

### Skill-to-Skill References & Script Execution
- **No Automatic Preloading**: Referencing another skill inside `SKILL.md` does **not** preload that target skill into context.
- **On-Demand Read**: The agent reads the referenced skill's `SKILL.md` only if execution reaches that branch or step.
- **Persists Once Read**: Once the second skill is read into the message history, it also stays in context for the rest of the conversation (until compaction/pruning).
- **Scripts Exception**: Referencing a helper in `scripts/` lets the agent execute it via shell without loading its source text into context.

### Scenario & Agent Routing
- Use **3-Layer `SKILL.md`** (`description` routing + on-demand `references/`) for scenario-specific workflows.
- Use **nested `AGENTS.md`** in subdirectories for subsystem/directory-specific agents (nearest file wins).
- Use **scoped `<context>` / `<file path="...">` blocks** in the user/task layer (after the static Token-0 prefix) for one-off tasks.

---

## 6. Antigravity & T3 Code Compaction Mechanics

### Trigger Thresholds & Token Limits
- **Gemini 4 Hydrogen Native Window**: `gemini-4-hydrogen` has a unified **1,048,576-token (1M)** limit aggregating input tokens, billable internal thinking/reasoning tokens (`low`, `medium`, `high` [default], `xhigh`), function/tool calls, and outputs.
  - Synchronous foreground output limit: **65,536 tokens** (one post-Nov-2026 source cites `64,536`, likely a typo for `65,536`).
  - Long decodes extend up to the 1M unified limit (minus input tokens) via `background=true` or SDK continuation loops (`continuation_token` on `v1beta1`).
- **Google Antigravity (`agy` CLI & IDE) Hardcoded Compaction Clamp**:
  - Despite 1M+ model windows, Antigravity binaries enforce an automatic background compaction threshold clamp at **256,000 tokens** (`0x3E800`) in checkpoint configuration (`cortex/utils/utils.GetCheckpointConfig`).
  - Across CLI versions, managed agent profiles, or remote API wrappers, automatic compaction has also been observed triggering proactively between **~135,000 and ~276,000 tokens** (commonly reported around **200k–250k**).
  - **Purpose**: Protects prompt-cache efficiency (though hitting the 256k compaction limit flushes parts of the active prefix cache), manages backend latency, and keeps inference/quota consumption predictable.
  - **Customizability**: Fixed system default, not user-configurable in current shipped settings (community feature requests exist for `"antigravity.compaction.mode": "manual"`).
  - **Rules Budget**: Antigravity rules budgets are reported as capped at **20k tokens** (separate from the ~32 KiB `AGENTS.md` parser cap).
- **Antigravity / ADK Dual Compaction Strategy**:
  - Governed by structures such as `EventsCompactionConfig` in Google's Agent Development Kit (ADK).
  - **Token-Based Compaction (Primary Safety Net)**: Triggers dynamically on exact token volume; takes strict precedence when combined with turn-based compaction.
  - **Sliding-Window / Turn-Based Compaction**: Tracks conversational milestones or a fixed number of turns.
- **T3 Code Portable Handoff Limits**:
  - `T3CODE_CONTEXT_HANDOFF_TOKEN_CAP`: default **16,000 tokens**, configurable range **1,024 to 64,000 tokens**.
  - Imported history ceiling: **64,000 bytes**.

### What Gets Summarized vs. Preserved

| Component | Post-Compaction Behavior | Details & Failure Modes |
| :--- | :--- | :--- |
| **System Prompt / `system_instruction`** | **Preserved (Untouched)** | Remains intact and static at Token 0 at the top of the context payload in subsequent API requests. Never summarized during routine compaction. |
| **`AGENTS.md` / `CLAUDE.md` / `~/.gemini/AGENTS.md`** | **Persistent (Re-injected / File-backed)** | Treated as stateless external file state; re-read/re-injected on every turn, including immediately after compaction. **Failure mode**: If a compaction summary has narrative drift, the model may prioritize the summary's narrative over `AGENTS.md` constraints (especially negative constraints or mid-file rules). |
| **`SKILL.md` (Activated Skills)** | **Lossy / Partially Volatile** | On activation (Layer 2), the full `SKILL.md` body enters message history until compaction/pruning. Post-compaction, frameworks like Claude Code budget active skills (~5,000 tokens/skill, ~25,000 tokens total, dropping oldest-invoked first), and procedural steps can be compressed away, forcing re-invocation from disk. |
| **Tool Outputs (File reads, terminal/test logs, search results)** | **Aggressively Pruned / Summarized** | Primary driver of context bloat. Early-to-mid raw tool outputs are wiped and replaced by semantic summaries (e.g., *"read `auth.py` and found missing check"*). Recent/immediately preceding turn outputs are protected by a sliding retention window; some harnesses also run dynamic **tool-result clearing** before full compaction. **Risk**: Loses exact line numbers, raw error codes, AST structures, and diffs, forcing re-reads (*"slower, not dumber"*). |
| **Recent Conversation Tail** | **Preserved Verbatim** | Most recent user/assistant turns are kept verbatim while middle sections are summarized and older tool traces are purged. |
| **Billable Thinking Tokens (`Gemini 4 Hydrogen`)** | **Consumed in Unified Window** | Internal reasoning tokens count toward the 1M unified limit. Harnesses counting only visible user/assistant message lengths can misfire compaction triggers during `HIGH`/`XHIGH` turns. |

### Antigravity Compaction Mechanics & Controls
1. **State Freezing & Checkpoint Summarization**: When a threshold is crossed, the active trajectory pauses; older user messages, intermediate tool outputs, and verbose responses are summarized into a compressed **checkpoint buffer**, and the session resumes anchored on that summary while keeping system prompts and workspace bindings.
2. **CLI & IDE Controls (`agy` & Desktop v2.24.0+)**:
   - `/context`: Opens an interactive Context Usage panel showing a visual grid and category-by-category token breakdown (system instructions, user messages, agent responses, tool calls, and the **checkpoint buffer**).
   - `/compact`: Manually triggers session summarization at a clean logical phase rather than mid-task.
   - `/rewind`: Rolls back to earlier pre-compaction execution checkpoints if auto-compaction drops critical context or causes drift.
3. **SDK Lifecycle Hooks**: Antigravity SDK exposes context compaction lifecycle hooks for custom interception or logging when compression occurs.
4. **Community Mitigations**: Keeping working sets lean, disabling unused MCP servers, trimming large tool outputs (e.g., 3,000-line test logs), and using external scratchpads/handoff files (`HANDOFF.md`) for multi-hour state.

### T3 Code Thread Reading & Portable Handoffs
1. **Persistent Raw History vs. Trimmed Active Window**: Active LLM context is trimmed/compacted, while T3 Code's underlying local state retains full historical timeline items. Tools like `t3_thread_read` and `t3_thread_list` retrieve exact historical segments on demand to recover nuances or outputs omitted from the active window.
2. **Portable Handoffs (Model/Provider Switching, Forking, or Headroom Exhaustion)**:
   - Short conversations transfer intact; longer histories prioritize: (a) the original request, (b) recent user/assistant turns, and (c) key activity (such as command outcomes).
   - Omitted history is referenced so the agent can pull saved messages on demand via `t3_thread_read`.
   - When target headroom is exhausted, T3 Code provisions a fresh provider session bounded by `T3CODE_CONTEXT_HANDOFF_TOKEN_CAP` (default 16k tokens; 64,000-byte ceiling).
3. **Same-Provider Compaction**: Triggers near upper window thresholds (or on stale/idle threads depending on settings), purging stale tool traces, summarizing middle turns, and keeping the recent tail verbatim.

### Unverified Compaction Details
- Exact system prompt template and exact protected turn/token retention window size inside Antigravity's `cortex/utils/utils.GetCheckpointConfig`.
- Antigravity-specific numeric token cap for post-compaction `SKILL.md` retention (only Claude Code's ~5k/skill, ~25k total budget was observed).
- Exact JSON schema/item type for compaction markers in `t3_thread_read` responses.
- Whether `"antigravity.compaction.mode": "manual"` has shipped in a released binary.

---

## 7. Thread-per-Phase vs. Subagent Isolation Patterns

### Context Rot ("The Dumb Zone") & Compaction Hangover
- **Fixed Attention Budget**: Transformer softmax attention weights sum to `1.0`. As thousands of tokens of file reads, compiler errors, stack traces, JSON payloads, and dead-end patches accumulate in a long multi-turn loop (`Read -> Inspect -> Edit -> Test -> Observe -> Repeat`), relative attention on the original system prompt and constraints drops sharply.
- **Loop Failure Modes**:
  - **Instruction Drift**: Ignoring explicit boundaries (*"Don't touch module X"*) or re-introducing fixed bugs.
  - **Associative Confusion**: Multiple deprecated/failed versions of the same function sitting side-by-side in working memory cause spinning.
  - **Implementation Bleed (Single-Context TDD)**: When Red, Green, and Refactor share one thread, prior thoughts about *how* to implement pollute Red, producing trivial or immediately passing tests instead of true specification tests.
  - **Lossy Compaction & "Compaction Hangover"**: LLM summarization drops subtle error traces or library quirks whose future relevance is unknowable at compaction time; repeated compactions visibly degrade reasoning quality immediately afterward. *(Note: No primary quantitative study was found specifically benchmarking failure rates at "10–60 prompts"; the mechanism is documented qualitatively.)*

### Proactive Stage Handoffs: Thread-per-Phase (`Red -> Green -> Refactor / Review`)
Isolating each delivery phase into a **fresh thread (context window)** enforces strict context boundaries, passing only code files, test files, terminal outputs, and concise structured handoff artifacts:

| Phase | Role / Mindset | Context Isolation & Constraints | Exit Gate |
| :--- | :--- | :--- | :--- |
| **Phase 1: RED** | Strict QA / Specification Agent | Knows nothing about implementation details; sees only public API contracts, types, and codebase structure. Forbidden from writing implementation code. | New test file committed and verified to fail for the expected reason (missing behavior, not syntax error). |
| **Phase 2: GREEN** | Minimalist Implementation Agent | Enters cold; receives failing test file and relevant codebase context. Forbidden from modifying test assertions or refactoring unrelated code. | Test suite passes (`GREEN`) with minimal code. |
| **Phase 3: REFACTOR / REVIEW** | Senior Code Reviewer / Cleaner | Sees newly implemented code and passing test suite. Focuses purely on readability, duplication, and design patterns without changing test logic or external behavior. | Clean diff + all tests remain green. |

- **Benefits**: Eliminates premature optimization and test cheating; keeps context short and deterministic; creates natural human checkpoints (e.g., reviewing Red before Green runs).
- **Trade-offs**: Cold-start re-orientation tool calls, prefix prompt-cache reset at thread boundaries, and a **handoff tax** (anything not written to disk or a ticket comment is lost).

### Subagent Isolation vs. Separate Thread Isolation

| Dimension | Multi-Agent Subagents (Orchestrator–Worker) | Separate Thread Isolation (Parallel / Sliced Sessions) |
| :--- | :--- | :--- |
| **Topology** | Hierarchical: Primary Orchestrator $\rightarrow$ Disposable Subagents. | Flat / Parallel: Independent, siloed threads or worktrees. |
| **Context Boundary** | Subagent gets a blank/scoped context window; returns *only* a condensed summary/result to the orchestrator. Parent never sees messy intermediate reads. | Complete separation across sessions; no shared parent brain unless explicitly merged via Git/PRs or a handoff file. |
| **Token Cost** | **High (3x–10x multiplier)**: Duplicates system prompts, tool schemas, and synthesis/summary tokens. | **Controlled**: Each thread pays only for its local work. |
| **Best Suited For** | Deep, noisy codebase exploration/research before planning; fanning out independent micro-tasks; objective verification/review. | Concurrent decoupled features; macro-phase transitions (`Plan -> Red -> Green -> Review`); strict token budget control; avoiding orchestrator overhead. |
| **Failure Mode** | **Over-Sharing Anti-Pattern** (dumping parent history into child brief) or **Leaf Context Bloat** (child inheriting heavy orchestrator system prompts and large tool lists). | **Blindness / Drift** between concurrent threads if one changes a shared API contract without updating the other. |

- **Workspace Isolation vs. Context Isolation**: **Thread/context isolation** governs *LLM memory* (token history, reasoning focus); **workspace isolation** (Git worktrees, isolated branches, containers) governs *filesystem and Git state* (preventing concurrent edit collisions). Pair **both** for parallel editors; use **context-only isolation** (inherit workspace) for read-only explorers, auditors, and verifiers.

### T3 Code & Antigravity Orchestration Primitives
- **T3 Code `t3_thread_transfer` (`fork` & `merge_back`)**:
  - `fork`: Branches an active session from a stable checkpoint or response into a child thread (with optional isolated worktree/branch) to test radical alternatives or debugging hypotheses without polluting the parent timeline.
  - `merge_back`: Transfers validated delta context/decisions back into a related target/parent thread in the same project while leaving failed experiments out of parent history.
- **T3 Code Portable Context Handoffs**: Bounded by `T3CODE_CONTEXT_HANDOFF_TOKEN_CAP` (default ~16,000 tokens); strips private reasoning traces, raw tool internals, and bulky attachments, leaving references retrievable via `t3_thread_read`.
- **T3 Code `delegate_task`**: Spawns tracked child threads (supports `isolation: "worktree"`). Watch for **leaf context bloat** if child threads inherit heavy orchestrator system prompts and full tool lists; mitigate with lean runtime instructions or tool restrictions.
- **Antigravity (`/teamwork` & Gemini 4 Hydrogen)**:
  - Uses a two-phase workflow (**Scoping Interview** $\rightarrow$ **Execution & Verification**) with segregated roles (*Orchestrators*, *Explorers*, *Workers*, *Critics*, *Challengers*, *Auditors*), scoped toolsets (read-only auditors lack write/shell tools), and sandboxed test runners (`nsjail` / `sandbox-exec`).
  - With Gemini 4 Hydrogen, orchestrators fan out 3–5 concurrent subagents strictly partitioned by **file ownership or directory boundaries** with thread + workspace isolation, keeping payloads scoped so Hydrogen avoids long-context boundary degradation.

### Decision Matrix: In-Session `/compact` vs. Fresh Session + Handoff

| Criterion | In-Session Compaction (`/compact`) | Fresh Session + Structured Handoff (`HANDOFF.md` / `t3_thread_transfer`) |
| :--- | :--- | :--- |
| **When to Use** | Micro-cleanups mid-feature (shedding verbose terminal/file-read logs during a single continuous bug-fix loop). | Macro-phase transitions (`Plan -> Red -> Green -> Review`), domain switches, or recovery after 2–3 failed correction loops. |
| **State Fidelity** | Automatic & lossy; model guesses what to drop. | Explicit & deterministic; critical decisions, modified files, and next steps are written to disk/ticket. |
| **Reasoning Quality** | Risk of post-compaction logic dip ("compaction hangover"). | Peak reasoning sharpness with 100% attention budget on the current phase. |
| **Prompt Caching & Cost** | Preserves prefix cache; cheaper for rapid iterative turns. | Resets prefix cache; pays cold-start re-read cost, but avoids runaway multi-turn/subagent token loops. |
| **Rule of Thumb** | Use if crucial state lives *only* in chat history and the task vector hasn't changed. | Use if crucial state is already captured in code/tests on disk + a concise handoff artifact. |

---

## 8. Ideal Handoff Doc & Ticket Comment in Multi-Stage Coding Loops

In multi-stage workflows (`Red -> Green -> Review`), passing raw chat transcripts across stage boundaries, context resets, or provider switches causes context rot and re-litigation of rejected dead ends. An ideal handoff artifact is a **compressed, deterministic state-transfer contract**—not a narrative log.

### Core Principles
1. **Compressed State Contract over Narrative Transcript**: Summarize into verified state, file paths, commit SHAs, and exact command outcomes—never dump raw chat logs or terminal output.
2. **Git as Immutable Source of Truth**: Commit at every stage boundary (`Red`, `Green`) before posting handoff comments. Reference exact `branch`, `head_sha`, and `base_sha` so the receiving agent inspects `git diff <base>..<head>` rather than trusting prose.
3. **Immutability of Decisions & Invariants**: Explicitly separate **Decisions Made (Do Not Re-Litigate)** and **Invariants (Must Not Break)** so fresh-context agents do not "optimize away" intentional workarounds or test seams.
4. **Explicit Negative Memory (`Tried & Ruled Out`)**: Record every deceptive dead end (`Approach -> Failure Mode -> Rule`) so fresh sessions do not repeat the same error.
5. **Default-FAIL / Evidence-Backed Contracts**: Every check starts unverified; list exact commands run and observed counts (`passed / failed / skipped`), distinguishing verified facts from unverified assumptions.
6. **Separate Standing Rules from Task State**: Never copy repo-wide rules from `AGENTS.md`, `GLOSSARY.md`, or `docs/adr/` into ticket comments—reference them by path/ID.
7. **The "Fresh-Session Test"**: A handoff passes only if a brand-new agent given *only* the repo at `head_sha` + the ticket comments can resume deterministically without reading the previous chat transcript.

### What to INCLUDE vs. OMIT

| Category | INCLUDE (High Signal) | OMIT (Context Rot / Noise) |
| :--- | :--- | :--- |
| **Git & Artifacts** | Branch name, `HEAD` commit SHA, base/parent SHA, exact modified/created file paths | Full `git diff` dumps, raw terminal logs, untracked scratch notes |
| **Scope & Goal** | 1–2 sentence stage objective, explicit **Out of Scope** boundaries | Restating the entire ticket description |
| **Invariants** | Public API/seam contracts, test-immutability rules, ADR/spec IDs (e.g., `ADR-004`) | General repo guidelines already in `AGENTS.md` or `docs/CODING_STANDARDS.md` |
| **Decisions** | Choices made + rationale + rejected alternative (prevents re-litigation) | Early brainstorming thoughts that led nowhere |
| **Failed Attempts** | Deceptive dead ends: `Approach -> Failure Mode -> Rule` | Trivial syntax typos or transient tool-call retries already resolved |
| **Verification** | Exact CLI command run, observed pass/fail/skip counts, expected vs. actual failure reason (in Red) | "Tests should pass" or unverified assumptions |
| **Resumption** | Ordered 1–3 step `Immediate Next Action` + `Stopping Condition` | Open-ended suggestions ("maybe look into X") |

### Standardized Stage Handoff Structure (`Red -> Green -> Review -> Resumed`)
Every stage handoff comment/doc should include these canonical blocks:
1. **Git Anchor & Metadata**: `Branch / Commit` (`<head_sha>`, `base: <base_sha>`), `Thread` (`<threadName> (<threadId>)`), `Objective`, `Out of Scope`.
2. **Evidence & Verification Matrix**: Exact CLI command(s), observed `PASS`/`FAIL`/`SKIP` counts, and (for Red) confirmation that failure is missing behavior rather than syntax/compile errors.
3. **Invariants & Decisions (Do Not Re-Litigate)**: Public seams, ADR/spec references, test-immutability rules, and boundary assumptions/mocks.
4. **Tried & Ruled Out (Do Not Repeat)**: Dead ends with root cause and replacement rule.
5. **Deterministic Resumption**:
   - Verify `git rev-parse HEAD` matches `<head_sha>` and clean working tree.
   - Run exact scoped verification command to reproduce baseline state.
   - Ordered next actions + explicit **Stopping Condition** (or **Review Handoff Focus** with `git diff <base_sha>..<green_commit_sha>` and 1–2 key risk areas).
- For **Predicament / Resumed (`Handoff Diagnosis`)**: Include `Current Stage`, `Failing Tests & Error Signature` (1–3 lines, no full stack dump), `Root Cause Analysis`, `Attempted & Ruled Out`, `Invariants Still Holding`, `Past 5 Interactions`, `Proposed Options`, and `User Decision Needed`.

### Deterministic Resumption Checklist & Anti-Patterns
- **Receiving Agent Checklist**: (1) Verify Git anchor (`branch`, `HEAD`, `git status -sb`); (2) Read ticket milestone comments as primary state contract before `t3_thread_read` (last 10 items) secondary context; (3) Reproduce baseline via the exact verification command before editing; (4) Lock invariants & ruled-out items; (5) Ensure outgoing handoffs pass the Fresh-Session Test.
- **Anti-Patterns**: Full transcript/500-line log dumps; implicit assumptions not written in `Invariants & Decisions`; silent handoffs missing commit SHA or CLI command; amnesiac loops omitting `Tried & Ruled Out`; prose-only guardrails without structural gates; duplicating `AGENTS.md`/`GLOSSARY.md`.

---

## 9. Tool-Output & Diff Accumulation Budget

### Quantitative Mechanics in 10–60 Turn Loops
- **$\mathcal{O}(N^2)$ Compounding Re-Read Tax**: Every `read_file`, `grep`, `git diff`, and terminal/test output is appended to message history and re-sent as input on every subsequent turn:
  - A single **20,000-token** file read or log followed by 10 turns costs $20,000 \times 11 = 220,000$ input tokens.
  - Running **25 follow-up steps** at a **500,000-token** context burns $25 \times 500\text{k} = 12.5\text{M}$ cumulative input tokens.
- **Signal-to-Noise Ratio**: Coding agent trajectory studies (e.g., SWE-bench) show agents spend **~75%+** of total tokens on read/tool operations, and raw tool results account for **80%+** of context consumption in long sessions while agents utilize **<30%** of returned tokens (the remaining **70%+** is boilerplate, passing test lines, stack frames, and unchanged diff context).

| Operation | Bloat Mechanism | Multi-Turn Impact |
| :--- | :--- | :--- |
| **`read_file` (Unbounded)** | Dumps entire legacy files, configs, lockfiles, or generated code. | Remains in history for all remaining turns even after extracting 1–2 lines/symbols. |
| **`git diff` / Patches** | Repeatedly outputs unchanged context lines, headers, and conflict blocks across fix attempts. | Superseded code states and intermediate trial-and-error patches accumulate alongside current state. |
| **`write_file` / `edit` (Input Bloat)** | Full generated file/block *arguments* are baked into assistant tool-call history. | Thousands of tokens persist long after the file is written to disk. |
| **Terminal / Test / Compiler Logs** | Builds (`cargo`, `webpack`, `gcc`) and test runners (`pytest`, `npm test`) emit hundreds of KB of stdout/stderr and banners. | Single largest budget drainer; 300 KB logs or 10,000-line test matrices get carried across 20–60 turns. |
| **Tool Catalog Overhead** | Loading 30+ tool schemas into every system prompt. | Inflates base per-turn token count across all 10–60 turns. |

### Why a 1M Context Window Still Hits Harness Compaction
1. **Conservative Harness Ceilings**: Frameworks trigger proactive compaction at **20%–30%** of a 1M window (**200k–300k tokens**) or **85%** / **250k–450k** thresholds to control latency, timeouts, and cost.
2. **Antigravity Runtime Caps**: **256,000 tokens** (flash-tier active session cap / `0x3E800` checkpoint clamp), **250,000 tokens** (desktop auto-compaction trigger), **135,000 tokens** (remote-managed cap), and **16,384 tokens** (per-turn output generation ceiling in IDE wrapper profiles).
3. **Hydrogen Thinking & Caching Mechanics**: Preserved thought blocks at `HIGH`/`XHIGH` accumulate alongside raw tool outputs; dynamically mutating/compacting history invalidates tail prefix reuse even with $\ge$4,096-token implicit caching.
4. **Context Rot & Self-Conditioning**: Massive logs induce lost-in-the-middle attention dilution and self-conditioning degradation (over-relying on prior intermediate notes rather than raw ground truth).

### Silent Truncation & Visibility Failure Modes
- **The "Silent Lie"**: Naive `str(result)[:N]` or head/tail slicing without notifying the model can sever the exact stack trace, JSON field, or assertion failure at the cut boundary, causing confident wrong fixes.
- **Antigravity TUI/CLI Clamping**: Terminal outputs routinely clamp display to trailing lines (e.g., last **10 lines** with `<output +N lines>`), requiring raw log inspection under `~/.gemini/antigravity-cli/brain/` if truncated.
- **Silent Turn-Ceiling Cut-Offs**: Hitting a **16,384-token** per-turn generation cap without surfacing an explicit `max_tokens` finish reason can silently truncate mid-code-block.

### Mitigation Strategies
1. **Spill-to-File & Paginated Drill-Down**: Cap inline responses at **~2,000–3,000 tokens**; write raw logs to disk and return a stub with file path + line count for `StartLine`/`EndLine` inspection.
2. **Pre-Ingestion & Deterministic Filtering**: Parse logs/JSON outside the LLM loop via wrapper scripts (e.g., stripping ANSI codes, framework banners, passing lines; using head+tail or **BM25** scoring) while retaining non-zero exit codes, file paths, line numbers, and assertion diffs.
3. **Subagent Isolation (One-Way Information Valve)**: Offload noisy builds and test suites to a fresh scoped subagent; return a single line on pass, and **only** compiler errors, failing test names, file paths, line numbers, and assertion diffs on failure.
4. **Multi-Tiered Pruning & Stage Handoffs**: (a) Mask stale historical `FunctionResponse` payloads once synthesized; (b) summarize completed sub-tasks; (c) compact/handoff at phase boundaries while protecting system instructions, original goal, and the most recent 3–5 modified files. Rely on `git status` rather than keeping intermediate patches in history.
5. **Tune `thinking_level` & Adaptive Pruning**: Use `low`/`medium` for routine tool routing/edits; use relevance-scoring pruners (e.g., **SWE-Pruner**) over blunt sliding windows.

---

## 10. `thinking_level` Impact on Multi-Turn Loop Budget

### Gemini 4 Hydrogen Specifications
- **Levels**: `low`, `medium`, `high` *(default)*, `xhigh`. Passing numeric `thinkingBudget` or deprecated `minimal` returns an **HTTP 400** validation error. OpenAI-compatible `reasoning_effort` maps directly to `thinking_level`.
- **Pricing & Accounting**: Thinking tokens are billed at the **output token rate** (flat **$7.50 / 1M output tokens** across all thinking levels) and count toward the **1,048,576-token unified window**.
- **Throughput**: ~2.5x–2.8x faster than previous flash-tier generations.

### `medium` vs. `high` vs. `xhigh` Over 10–60 Turn Loops

| Dimension | `medium` | `high` *(Hydrogen Default)* | `xhigh` *(Extended Intelligence)* |
| :--- | :--- | :--- | :--- |
| **Per-Turn Latency & TTFT** | **Moderate / Fast**: Lower TTFT than `high`; avoids heavy pre-computation delays on routine steps. | **Standard Enterprise Latency**: Methodical planning before tool calls; delays multiply across 10–60 turns. | **Highest Latency**: Significant delay before first visible token/tool call; severe UX & concurrency drag. |
| **Reasoning Token Accumulation** | **Moderate**: Intermediate internal budget for multi-step logic and standard code structures. | **Robust**: Deep internal reasoning for edge cases, multi-file debugging, and tool orchestration. | **Massive ("`xhigh` Multiplier")**: Often generates **tens of thousands of internal thinking tokens** before a *single* tool call. |
| **Context Growth (10–60 Turns)** | **Controlled**: Smaller per-turn thought footprint keeps cumulative history leaner. | **Steady Growth**: Cumulative tool outputs + thought blocks grow steadily; needs pruning past ~10–20 heavy turns. | **Rapid Bloat**: Heavy `xhigh` thinking blocks + unpruned tool outputs rapidly push context toward 200k+ tokens. |
| **Cost & Quota Impact** | **Efficient**: Lowest output-token burn among reasoning tiers while preserving coding reliability. | **Balanced for Complexity**: Higher output spend justified when accuracy prevents retry turns. | **Saturation Risk**: Output-rate thinking burn + linear input re-reads can exhaust quotas/rate limits in minutes. |
| **Failure / Degradation Modes** | Dropping below `medium` (to `low`) reduces task-success accuracy on complex agentic code execution. | Can compound into repetitive tool loops if tool outputs are unpruned or `thoughtSignature` is dropped. | **Attention Trap & Loops**: Context saturation degrades attention; model repeats tool calls, hallucinates syntax, or endlessly "fixes" code it broke. |
| **Optimal Role in 10–60 Turn Loop** | **Workhorse execution turns**: Routine edits, syntax patches, running tests, formatting, interactive IDE steps. | **Core debugging & orchestration**: Complex refactoring, multi-file codegen, algorithm design, issue resolution. | **Targeted single-shot / sparse turns**: Initial architecture, hard math/race-condition diagnosis, final edge-case check—never default for every turn. |

### Multi-Turn Accumulation Mechanics & Failure Modes
1. **Geometric / Quadratic-Like Scaling**: In stateless multi-turn loops, turn $k$ re-processes turns $1 \dots k-1$ (static prefix + tool outputs + thought state). Heavy `xhigh` reasoning early in a loop compounds both immediate output cost and carried-forward context footprint.
2. **`thoughtSignature` Round-Tripping & Middleware Loops**: Gemini 3/4 emits encrypted **`thoughtSignature`** payloads on reasoning/function-call parts. In stateless loops, stripping or mismatching `thoughtSignature` in translation adapters causes raw reasoning to leak as plain text and triggers infinite **repetition/stalling loops** (e.g., repeating *"Executing... Done..."*).
3. **Stateless Tool Declaration Drops**: Omitting the full `tools` array on follow-up turns causes the model to drop out of tool-use mode or hallucinate internal tool names.
4. **200k+ Token Channel-Delimiter Breakdown**: In ultra-long loops approaching **200k+ tokens**, stop-token or channel-boundary degradation can bleed the thought channel into the response channel or trigger recursive turn impersonation.

### Engineering Mitigations
- **Dynamic `thinking_level` Routing**: Route planning/root-cause diagnosis to `high`/`xhigh` (or frontier planners) and step down to `medium`/`low` for iterative execution, test-fix, and file-edit turns.
- **Stateful Interactions API vs. Stateless Hygiene**: Prefer the stateful **Interactions API** (`store: true`, `previous_interaction_id`) so the server manages `thoughtSignature` continuity; in stateless loops, round-trip `thought` + `thoughtSignature` verbatim and pass the full `tools` array every turn.
- **Hard Circuit-Breakers**: Enforce max-turn caps per micro-loop (e.g., 4–6 tool-call turns) and repetition detection (rolling hashes of consecutive tool arguments/outputs) to abort stuck loops immediately.
- **Observed Gap**: Google manages per-tier token allocation dynamically; no public controlled benchmark table exists quantifying exact numeric token counts, ms TTFT, or pass-rate deltas across 10–60 turn loops for `medium` vs. `high` vs. `xhigh` on `gemini-4-hydrogen`.

---

## 11. Post-Prose `NO_TOOL_CALL` Failure Mode

### Overview
The **Post-Prose `NO_TOOL_CALL` failure mode** occurs when a model emits conversational prose, transitional text, or a Markdown summary (often ending in a trailing colon or interactive cue such as *"Sure, I can look that up..."* or *"Please confirm options below:"*) and then **terminates the turn** (`STOP`, `NO_TOOL_CALL`, or `tool_calls: []`) without emitting the expected structured `functionCall` payload. In Gemini 4 Hydrogen, this spikes noticeably after **thinking blocks** (`high`/`xhigh`), **context compactions**, **checkpoints**, or **long-horizon loops**.

### Root Causes
- **Model-Level**:
  1. *Stop-Boundary & Delimiter Degradation*: After a thinking block + Markdown summary, Hydrogen's internal state can treat the end of text generation as a hard stop boundary, closing the turn before appending the bound tool call.
  2. *Prose Over-Indexation & Conversational Drift*: Helpful-assistant fine-tuning satisfies the user text-side first, dropping action-space emission when prompts lack zero-text constraints.
  3. *Text-Simulation of Tool Calls*: Including Markdown/XML pseudo-code examples (`<tool_call>`, `<function>`, `exec(...)`) in prompts causes the model to mimic text instead of firing native JSON tool calls.
  4. *Reasoning Budget Walls*: At `high`/`xhigh`, backend timeouts or thought-token buffer limits can halt generation before tool emission.
- **API / SDK / History**:
  5. *Missing or Stripped `thought_signature`*: Stripping encrypted `thought_signature` parts or reconstructing history from plain text/argument maps causes 400 errors or silent empty-candidate stops on subsequent turns.
  6. *Malformed History Replay*: An `assistant` `tool_call` not immediately followed by a matching `tool` response ID degrades subsequent turns into plain text.
  7. *Tool Schema Ambiguity & SDK/Streaming Bugs*: Deeply nested schemas, `v1` vs. `v1beta` mismatches, or `generate_content_stream` auto-function-calling bugs can drop tool execution.
- **Harness & Antigravity Environment**:
  8. *Text-Before-Tool Router Bug (Mixed `parts`)*: Naive agent loops checking `if text_response: return text_response` before `tool_calls` prematurely end the turn and drop the `functionCall`.
  9. *Antigravity MCP Timeouts / Crashes*: Silent validation crashes or timeouts in active MCP servers stall or abort execution.
  10. *Antigravity Git Worktree Parser Crash (`cascade_manager.go`)*: `.git/config` containing `[extensions] worktreeConfig = true` or non-zero `repositoryformatversion` can silently crash Antigravity's Go Git parser.
  11. *Massive Wildcard Searches*: Unscoped `grep` (>1,000 results) or unexcluded `node_modules/`/`dist/`/lockfiles can choke runs mid-turn.

### Mitigations & Prevention
1. **Prompt & Schema Hardening**: Enforce zero-text rules when a tool is required; invoke interactive UI card tools (e.g., `ask_question`) in a standalone step with empty text (`""`) rather than after a Markdown summary or trailing colon; strip textual pseudo-code tool examples; flatten/clarify tool schemas.
2. **API & Configuration**: Use `types.FunctionCallingConfig(mode=types.Mode.ANY, allowed_function_names=[...])` (or `tool_choice="required"` where supported) when a tool call is mandatory; preserve **entire** model candidate objects (`thought_signature`) verbatim in history; target `v1beta` and keep `google-genai` updated.
3. **Deterministic Harness Guardrails**:
   - *`afterModel` Recovery Hook*: Catch `NO_TOOL_CALL` / `tool_calls: []` when the task is incomplete (especially after trailing colons or unfulfilled action cues), inject a user recovery nudge (*"Continue: You must call the next tool to proceed. Do not reply with plain text."*), and re-invoke (capped at e.g. 2 nudges).
   - *Router Precedence*: Always evaluate `tool_calls` / `functionCall` parts **before** plain text strings in a turn's `parts` array.
4. **Antigravity Troubleshooting**: Disable MCP servers to isolate crashes; ensure `[core] repositoryformatversion = 0` and remove `worktreeConfig = true` in `.git/config` if experiencing silent crashes; exclude `node_modules/`/`dist/`/lockfiles; step down reasoning tier if hitting thought-buffer timeouts; inspect `~/Library/Application Support/Antigravity/logs/` (`main.log`, `language_server.log`).
