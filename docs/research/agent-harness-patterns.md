# Agent Harness Patterns

Model-agnostic engineering reference for repository instructions (`AGENTS.md`), progressive skill loading (`SKILL.md`), context-window economics, multi-agent/thread isolation, and deterministic enforcement.

---

## Tier 1: Declarative Context (`AGENTS.md` & `SKILL.md`)

### 1.1 `AGENTS.md` Budgets, Standardization & Thin Index

- **Empirical Metrics & Budgets**:
  - **ETH Zurich / LogicStar.ai Study**: Auto-generated repository context files (e.g., `/init`) **reduce task success rates by ~2–3%** compared to no context file; human-curated files improve resolution by **~+4%** on average; both consistently **increase inference costs by >20%**. Trace analysis shows agents over-comply—following structural summaries and over-prescriptive rules too literally, causing excessive exploration and redundant test runs.
  - **Optimal Root Length**: **60–100 lines** (hard ceiling **150 lines**; compliance cliff at **300–500 lines**).
  - **Token Budget**: **500–2,000 tokens** (some platforms enforce a `~32 KiB` parser cap).
  - **Instruction Ceiling**: Frontier LLMs degrade in instruction-following consistency past **150–200 total instructions**.
  - **Loop Multiplier Effect**: In multi-step agent loops, every token in `AGENTS.md` is re-sent on every iteration, multiplying token cost across the entire execution history.
- **Standardization & Thin Index Pattern**:
  - **Universal Standard (AAIF)**: `AGENTS.md` is governed under the Linux Foundation's Agentic AI Foundation as the portable repository instruction standard across Antigravity, Gemini CLI, T3 Code, Claude Code, Codex, Cursor, Windsurf, and Copilot. Maintain a single source of truth via symlinks (`CLAUDE.md -> AGENTS.md`).
  - **Index / Map Pattern ("Just-in-Time, Not Just-in-Case")**: Keep root `AGENTS.md` as a minimal routing map (one-sentence project purpose, package manager, exact CLI build/test/lint commands, architectural boundaries, and **pointers to `docs/`** rather than copied snippets that go stale).
  - **Monorepo Nested Files**: Add lightweight subdirectory `AGENTS.md` files only when subprojects have genuinely distinct commands or rules; inherit root defaults without duplication. Use `.gitignore`d `AGENTS.local.md` for personal preferences.
  - **Iterative Maintenance**: Start minimal, add rules only when an agent repeats a mistake, and prune rarely invoked rules based on token tracking.

### 1.2 Instruction Framing & Authoring Anti-Patterns

- **Compliance Hierarchy (Highest -> Lowest)**:
  1. **Prescriptive (Positive)**: *"Always use X"* — highest compliance by narrowing the search space.
  2. **Explanatory**: Stating *why* — helps reasoning models generalize.
  3. **Prohibitive (Negative)**: *"Do not X"* — triggers the Pink Elephant effect and goal conflict under task pressure.
  4. **Conditional**: *"If Y happens, avoid X"* — lowest compliance because conditions are dropped over long tool-call loops.
  - When a hard negative boundary is required, pair it with an explicit fallback action (*"Never edit `/legacy`. If a fix requires it, stop and ask."*) and backstop it with hooks/linters (see `4.1`).
- **Anti-Patterns to Eliminate**:
  1. **Kitchen-Sink `AGENTS.md` (Context Rot)**: Dumping 400+ lines of wikis, glossaries, schemas, and style guides into root `AGENTS.md`.
  2. **Auto-Generated Repo Summaries (`/init`)**: Redundant folder/framework summaries that agents can infer from the file tree (degrades success by `2–3%`).
  3. **Aspirational Prose**: Subjective advice (*"write clean, modular TypeScript"*, *"when X is ambiguous"*).
  4. **Lint Leakage**: Appending prose rules for mechanical checks that belong in linters or hooks (see `4.1`).
  5. **Silent Completion / Missing Definition of Done**: Omitting exact terminal verification commands.
  6. **Unbounded Command Output**: Running verbose commands (`git log`, full test dumps) without output caps (see `2.2`).
  7. **Stale Instructions & Untrusted Execution**: Outdated commands or running agents in untrusted cloned repos where `AGENTS.md` directives execute as policy.

### 1.3 Skills (`SKILL.md`) & Progressive Disclosure

- **3-Layer Progressive Disclosure**:
  1. **Layer 1 (Index / Frontmatter)**: Only `name` and tightly-scoped `description` stay in persistent context ("description engineering" drives accurate routing).
  2. **Layer 2 (Body / `SKILL.md`)**: Loaded dynamically only when a prompt matches the skill description; **stays in context for the remainder of the conversation** (until compaction/pruning).
  3. **Layer 3 (On-Demand Assets)**: `references/`, `scripts/`, `assets/` read/executed only when triggered.
- **Skill-to-Skill References**: Referencing another skill inside `SKILL.md` does **not** preload it; the agent reads it only if execution reaches that branch.
- **Scripts Exception**: Referencing a helper in `scripts/` lets the agent execute it via shell without loading its source text into context.

### 1.4 Persistent Memory & Dynamic Context Injection

- *Placeholder — no verified cross-harness patterns captured yet.*

---

## Tier 2: In-Session Context & Token Economics

### 2.1 Attention Decay, Context Rot & Compaction vs. Handoffs

- **Fixed Attention Budget**: Transformer softmax attention weights sum to `1.0`. As thousands of tokens of file reads, compiler errors, and dead-end patches accumulate in a long loop, relative attention on the original system prompt and constraints drops sharply (instruction drift, associative confusion, lossy compaction / "compaction hangover").
- **Decision Matrix: In-Session `/compact` vs. Fresh Session + Handoff**:

| Criterion | In-Session Compaction (`/compact`) | Fresh Session + Structured Handoff (`HANDOFF.md`) | Notes |
| :--- | :--- | :--- | :--- |
| **When to Use** | Micro-cleanups mid-feature (shedding verbose terminal/file-read logs during a single continuous bug-fix loop). | Macro-phase transitions, domain switches, or recovery after 2–3 failed correction loops. | Prefer fresh handoffs at phase boundaries to reset attention pressure. |
| **State Fidelity** | Automatic & lossy; model guesses what to drop. | Explicit & deterministic; critical decisions, modified files, and next steps are written to disk/ticket. | Structured handoffs avoid silently losing constraints across resets. |
| **Reasoning Quality** | Risk of post-compaction logic dip ("compaction hangover"). | Peak reasoning sharpness with `100%` attention budget on the current phase. | Use fresh sessions when debugging stalls or accuracy degrades. |
| **Prompt Caching & Cost** | Preserves prefix cache; cheaper for rapid iterative turns. | Resets prefix cache; pays cold-start re-read cost, but avoids runaway multi-turn/subagent token loops. | Balance cache warmth against loop length and failure-recovery cost. |

### 2.2 Tool-Output & Diff Accumulation Budget

- **$\mathcal{O}(N^2)$ Compounding Re-Read Tax**: Every `read_file`, `grep`, `git diff`, and terminal/test output is appended to message history and re-sent on every subsequent turn (e.g., a `20k`-token log followed by `10` turns costs $20,000 \times 11 = 220,000$ input tokens).
- **Signal-to-Noise Ratio**: Coding agent trajectory studies show agents spend **~75%+** of total tokens on read/tool operations, and raw tool results account for **80%+** of context consumption while agents utilize **<30%** of returned tokens.
- **Mitigation Strategies**:
  1. **Spill-to-File & Paginated Drill-Down**: Cap inline responses at **~2,000–3,000 tokens**; write raw logs to disk and return a stub with file path + line count for `StartLine`/`EndLine` inspection.
  2. **Pre-Ingestion & Deterministic Filtering**: Parse logs/JSON outside the LLM loop via wrapper scripts (stripping ANSI codes, framework banners, passing lines) while retaining non-zero exit codes, file paths, line numbers, and assertion diffs.
  3. **Subagent Isolation (One-Way Information Valve)**: Offload noisy builds and test suites to a fresh scoped subagent; return a single line on pass, and **only** compiler errors, failing test names, file paths, line numbers, and assertion diffs on failure.
  4. **Multi-Tiered Pruning & Stage Handoffs**: Mask stale historical `FunctionResponse` payloads once synthesized; summarize completed sub-tasks; rely on `git status` rather than keeping intermediate patches in history.
  5. **Silent Truncation Avoidance**: Never slice strings (`str(result)[:N]`) without notifying the model of the cut boundary.

### 2.3 Prompt Prefix Caching & Diff-Compression Patterns

- *Placeholder — no verified cross-harness patterns captured yet.*

---

## Tier 3: Multi-Agent & Thread Isolation

### 3.1 Subagents vs. Parallel Thread Isolation

| Dimension | Multi-Agent Subagents (Orchestrator–Worker) | Separate Thread Isolation (Parallel / Sliced Sessions) | Notes |
| :--- | :--- | :--- | :--- |
| **Topology** | Hierarchical: Primary Orchestrator -> Disposable Subagents. | Flat / Parallel: Independent, siloed threads or worktrees. | Choose hierarchical when one brain must synthesize; flat when work slices are independent. |
| **Context Boundary** | Subagent gets a blank/scoped context window; returns *only* a condensed summary/result to the orchestrator. | Complete separation across sessions; no shared parent brain unless explicitly merged via Git/PRs or a handoff file. | Subagent return values act as a one-way information valve (see `2.2`). |
| **Token Cost** | **High (`3x–10x` multiplier)**: Duplicates system prompts, tool schemas, and synthesis/summary tokens. | **Controlled**: Each thread pays only for its local work. | Reserve subagents for high-noise or parallel read/verify tasks where isolation pays back the multiplier. |
| **Best Suited For** | Deep, noisy codebase exploration/research before planning; fanning out independent micro-tasks; objective verification/review. | Concurrent decoupled features; macro-phase transitions; strict token budget control; avoiding orchestrator overhead. | Avoid subagent loops for sequential single-file edits. |
| **Failure Mode** | **Over-Sharing Anti-Pattern** (dumping parent history into child brief) or **Leaf Context Bloat** (child inheriting heavy orchestrator prompts/tools). | **Blindness / Drift** between concurrent threads if one changes a shared API contract without updating the other. | Keep child briefs scoped and strip unnecessary orchestrator tools/prompts. |

### 3.2 Workspace vs. Context Isolation

- **Boundary Separation**: **Thread/context isolation** governs *LLM memory*; **workspace isolation** (Git worktrees, isolated branches, containers) governs *filesystem and Git state*.
- **Pairing Rule**: Pair **both** for parallel editors; use **context-only isolation** for read-only explorers, auditors, and verifiers.

### 3.3 Fan-Out / Fan-In, Swarms & Contract-Sync Protocols

- *Placeholder — no verified cross-harness patterns captured yet.*

---

## Tier 4: Deterministic Enforcement & Guardrails

### 4.1 3-Layer Enforcement Stack ("Prompts are suggestions, hooks are laws")

1. **Context & Guidance (`AGENTS.md`)**: Advisory; keep exact CLI commands, generated-code warnings, and architectural intent.
2. **Tooling & Interception (Agent Hooks)**: Pre-tool-use, post-tool-use, and stop/completion hooks intercept JSON payloads via `stdin` to deterministically block forbidden actions and gate completion until tests/lint pass.
3. **CI/CD & Repository Gates**: Linters (`dependency-cruiser`, Biome/ESLint, Ruff), typecheckers, and pre-commit hooks.

### 4.2 Hook Lifecycle Schemas, OS Sandboxing & Verification Gates

- *Placeholder — no verified cross-harness patterns captured yet.*
