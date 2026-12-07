# TDD Handoff Protocol & Multi-Stage Coding Loops

Standards for isolating delivery phases (`Red -> Green -> Refactor / Review`) into fresh threads and writing deterministic handoff contracts.

---

## 1. Proactive Stage Handoffs (`Red -> Green -> Refactor / Review`)

Isolating each delivery phase into a **fresh thread (context window)** enforces strict context boundaries, passing only code files, test files, terminal outputs, and concise structured handoff artifacts:

| Phase | Role / Mindset | Context Isolation & Constraints | Exit Gate |
| :--- | :--- | :--- | :--- |
| **Phase 1: RED** | Strict QA / Specification Agent | Knows nothing about implementation details; sees only public API contracts, types, and codebase structure. Forbidden from writing implementation code. | New test file committed and verified to fail for the expected reason (missing behavior, not syntax error). |
| **Phase 2: GREEN** | Minimalist Implementation Agent | Enters cold; receives failing test file and relevant codebase context. Forbidden from modifying test assertions or refactoring unrelated code. | Test suite passes (`GREEN`) with minimal code. |
| **Phase 3: REFACTOR / REVIEW** | Senior Code Reviewer / Cleaner | Sees newly implemented code and passing test suite. Focuses purely on readability, duplication, and design patterns without changing test logic or external behavior. | Clean diff + all tests remain green. |

- **Benefits**: Eliminates premature optimization and test cheating; keeps context short and deterministic; creates natural human checkpoints (e.g., reviewing Red before Green runs).
- **Trade-offs**: Cold-start re-orientation tool calls, prefix prompt-cache reset at thread boundaries, and a **handoff tax** (anything not written to disk or a ticket comment is lost).
- **T3 Thread & Delegation Boundaries**: Prefer a clean fresh thread over `t3_thread_transfer` (`fork`), which copies up to `T3CODE_CONTEXT_HANDOFF_TOKEN_CAP` (`16,000` tokens default, clamped `1,024`–`64,000`) / `HANDOFF_BYTE_CAP` (`64,000` B) while stripping reasoning traces, tool state, and attachments (`t3_worktree_handoff` detaches the provider, ends the current turn, and resumes in a new worktree; `buildRuntimeInstructions` re-injects runtime instructions after compaction). When delegating via `delegate_task`, isolate parallel writers with `isolation: "worktree"`; subagents cannot exceed parent permission mode or watch PRs.

---

## 2. Ideal Handoff Doc & Ticket Comment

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
| **Git & Artifacts** | Branch name, `HEAD` commit SHA, base/parent SHA, exact modified/created file paths | Full `git diff` dumps, raw terminal logs, untracked scratch notes, raw secrets/tokens/credentials |
| **Scope & Goal** | 1–2 sentence stage objective, explicit **Out of Scope** boundaries | Restating the entire ticket description |
| **Invariants** | Public API/seam contracts, test-immutability rules, ADR/spec IDs (e.g., `ADR-004`) | General repo guidelines already in `AGENTS.md` or `docs/CODING_STANDARDS.md` |
| **Decisions** | Choices made + rationale + rejected alternative (prevents re-litigation) | Early brainstorming thoughts that led nowhere |
| **Failed Attempts** | Deceptive dead ends: `Approach -> Failure Mode -> Rule` | Trivial syntax typos or transient tool-call retries already resolved |
| **Verification** | Exact CLI command run, observed pass/fail/skip counts, expected vs. actual failure reason (in Red) | "Tests should pass" or unverified assumptions |
| **Resumption** | Ordered 1–3 step `Immediate Next Action` + `Stopping Condition` | Open-ended suggestions ("maybe look into X") |

### Standardized Stage Handoff Structure (`Red -> Green -> Review -> Resumed`)
Every stage handoff comment/doc should include these canonical blocks:
1. **Git Anchor & Metadata**: `Branch / Commit` (`<head_sha>`, `base: <base_sha>`), `Thread` (`<threadName> (<threadId>)`), `Objective`, `Out of Scope`.
2. **Evidence & Verification Matrix**: Exact CLI command(s), observed `PASS`/`FAIL`/`SKIP` counts, and (for Red) confirmation that failure is missing behavior rather than syntax/compile errors plus the Red test inventory (`Test | Tractability | Description | Dependency | Location`, where `Tractability` is `Trivial` \| `Simple` \| `Moderate` \| `Complex`).
3. **Invariants & Decisions (Do Not Re-Litigate)**: Public seams, ADR/spec references, test-immutability rules, and boundary assumptions/mocks.
4. **Tried & Ruled Out (Do Not Repeat)**: Dead ends with root cause and replacement rule.
5. **Deterministic Resumption**:
   - Verify `git rev-parse HEAD` matches `<head_sha>` and clean working tree.
   - Run exact scoped verification command to reproduce baseline state.
   - Ordered next actions + explicit **Stopping Condition** (or **Review Handoff Focus** with `git diff <base_sha>..<green_commit_sha>` and 1–2 key risk areas).
- For **Predicament / Resumed (`Handoff Diagnosis`)**: Include `Current Stage`, `Failing Tests & Error Signature` (1–3 lines, no full stack dump), `Root Cause Analysis`, `Attempted & Ruled Out`, `Invariants Still Holding`, `Past 5 Interactions`, `Proposed Options`, and `User Decision Needed`.

### Deterministic Resumption Checklist & Anti-Patterns
- **Receiving Agent Checklist**: (1) Verify Git anchor (`branch`, `HEAD`, `git status -sb`) and reconcile modified files against `git diff <base>..<head>` rather than trusting prose file lists; (2) Read ticket milestone comments as primary state contract before `t3_thread_read` (last 10 items, or `view: "activity"`, `itemId`, `maxCharsPerItem: 4000` for omitted items) secondary context; (3) Reproduce baseline via the exact verification command before editing; (4) Lock invariants & ruled-out items; (5) Ensure outgoing handoffs pass the Fresh-Session Test.
- **Anti-Patterns**: Full transcript/500-line log dumps; implicit assumptions not written in `Invariants & Decisions`; silent handoffs missing commit SHA or CLI command; amnesiac loops omitting `Tried & Ruled Out`; prose-only guardrails without structural gates; duplicating `AGENTS.md`/`GLOSSARY.md`; echoing raw secrets or credentials into handoff comments.
