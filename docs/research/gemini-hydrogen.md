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
