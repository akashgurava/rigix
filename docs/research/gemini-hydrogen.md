# Gemini 4 Hydrogen & Antigravity Research

Comprehensive technical reference on **Gemini 4 Hydrogen (`gemini-4-hydrogen`)**, `thinking_level` mechanics, implicit caching, structured outputs, tool-calling reliability, and Google Antigravity / T3 Code harness behavior. Base snapshot verified **2026-12-03**, updated **2026-12-25** with December 2026 vendor documentation shifts, live Artificial Analysis **`v5.1`** re-benchmarks, `2027-01-12` caching pricing changes, and parity with [gemini-helium.md](gemini-helium.md).

Cross-references: [gemini-helium.md](gemini-helium.md) (successor model `gemini-helium`), [agent-harness-patterns.md](agent-harness-patterns.md) (harness & brief patterns), and [t3-code-orchestration.md](t3-code-orchestration.md) (T3 Code orchestration).

---

## Tier 1: Gemini 4 Hydrogen Model & API Core

### 1.1 Release Timeline, Model Variants, Pricing, Quotas & SDKs

- **GA Release & Official ID (`2026-11-12`)**: `gemini-4-hydrogen` reached GA on Free and Paid tiers in Google AI Studio / Gemini API (`generateContent` and Interactions API) ([AI Studio Changelog, 2026-11-12](https://aistudio.google.com/docs/changelog); [Model Page](https://aistudio.google.com/docs/models/gemini-4-hydrogen)) and across **`global`, `us`, and `eu` multi-regions** (ML processing in `us`, `eu`) on Google Cloud Gemini Enterprise Agent Platform ([Cloud Release Notes](https://docs.cloud.google.com/gemini-enterprise-agent-platform/release-notes); [Cloud Hydrogen](https://docs.cloud.google.com/gemini-enterprise-agent-platform/models/gemini/4-hydrogen)). Also serves as the default model for the `Antigravity` agent in Gemini Managed Agents ([AI Studio Changelog](https://aistudio.google.com/docs/changelog)).
- **Ecosystem & Successor Context (`2026-12-15`–`2026-12-23`)**:
  - `gemini-4-argon` deprecated **`2026-12-15`** (existing projects auto-route to `gemini-4-carbon`) ([AI Studio Changelog, 2026-12-15](https://aistudio.google.com/docs/changelog)).
  - Direct successor `gemini-helium` reached GA **`2026-12-18`** (see [gemini-helium.md](gemini-helium.md); CodeMender Preview uses `--model gemini-helium`, and `gemini-helium-cyber-permissive` launched **`2026-12-23`** via Fairwind allowlist). Active Gemini 4 lineup: `gemini-4-carbon`, `gemini-4-neon`, `gemini-4-hydrogen`, `gemini-helium`.
- **Unified Context Window & Output Cap**: **1,048,576 tokens (1M)** shared across input, internal thinking/reasoning tokens, function calls, and final outputs (`max combined output = 1,048,576 - input_tokens`); single-request foreground cap is **`65,536` tokens (`64K`)** for both streaming and non-streaming HTTP ([Model Page](https://aistudio.google.com/docs/models/gemini-4-hydrogen); [Long Decode](https://aistudio.google.com/docs/long-decode); [Cloud Hydrogen](https://docs.cloud.google.com/gemini-enterprise-agent-platform/models/gemini/4-hydrogen)).
- **Developer API Pricing Tiers (per 1M tokens in USD)** ([Pricing](https://aistudio.google.com/docs/pricing#gemini-4-hydrogen); [Hydrogen Pricing](https://aistudio.google.com/docs/models/gemini-4-hydrogen#pricing)):

| Tier | Input / 1M | Output / 1M *(incl. thinking)* | Implicit Cached Input / 1M *(95% off)* | Data Used to Train | Notes |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **Free** | `$0` | `$0` | `$0` | Yes | Rate-limited |
| **Standard (Paid)** | `$1.50` | `$7.50` | `$0.075` | No | Cache writes bill `1.25x` (`$1.875 / 1M`) starting `2027-01-12` (§2.1) |
| **Batch (Paid)** | `$0.75` | `$3.75` | `$0.0375` | No | `0.5x` Standard; exempt from `2027-01-12` cache-write fee initially ([Caching, 2026-12-11](https://aistudio.google.com/docs/caching)) |
| **Flex (Paid)** | `$0.75` | `$3.75` | `$0.0375` | No | `0.5x` Standard non-priority inference |
| **Priority (Paid)** | `$2.70` | `$13.50` | `$0.135` | No | `1.8x` Standard; `0.3x` Priority inference quota multiplier ([Rate Limits](https://aistudio.google.com/docs/rate-limits)) |

  *(Note: `Contributor` invite-only preview tier applies only to `Gemini Carbon` and `Gemini Neon` — **not** `gemini-4-hydrogen` or `gemini-helium`.)*

  - **Grounding with Google Search / Maps**: `5,000` free requests/month (account-wide quota shared across Gemini 3+ models), then `$14 / 1,000` queries (Search capped at `1,500` RPD; every processed/grounding token billed).
- **Throughput & Rate Limits**:
  - **Cloud Provisioned Throughput (Generative AI Scale Units, GSU)**: **`685 tokens/sec per GSU`** ([Cloud Release Notes](https://docs.cloud.google.com/gemini-enterprise-agent-platform/release-notes)).
  - **Interactive RPM / TPM / RPD**: `Unknown` — not published as static tables on Developer API docs (project-specific limits live in AI Studio) ([Rate Limits](https://aistudio.google.com/docs/rate-limits)).
  - **Rolling 10-minute spend caps & Batch caps**: `$10` (Tier 1), `$200` (Tier 2/3); cache-hit tokens count at discounted rate toward spend limits and `1:1` toward TPM. Batch enqueued tokens: **`3,000,000` (Tier 1)**, **`400,000,000` (Tier 2)**, **`1,000,000,000` (Tier 3)**; `100` concurrent batch requests, `2 GB` input file, `20 GB` storage ([Rate Limits](https://aistudio.google.com/docs/rate-limits)).
- **Multimodal Defaults, Office Docs, Input Caps & Unsupported Capabilities**:
  - Accepts text, images, audio, video, PDF, Microsoft Office (`.docx`, `.doc`, `.dotx`, `.pptx`, `.ppt`, `.xlsx`, `.xls`), and OpenDocument (`.odt`, `.odp`, `.ods`) inline, via Files API / Cloud Storage (`gs://`), and inside multimodal `FunctionResponse` parts ([Document Processing, 2026-12-18](https://aistudio.google.com/docs/document-processing); [Cloud Hydrogen](https://docs.cloud.google.com/gemini-enterprise-agent-platform/models/gemini/4-hydrogen)).
  - **PDF default billing (`2026-12-18` upstream doc clarification)**: Unlike `gemini-helium` (which sends `page_image` only by default), **Hydrogen, Carbon, and Neon send AND bill both rendered `page_image` (288 DPI) AND extracted embedded `page_text` by default**. Pass `content_layers: ["page_image"]` explicitly to avoid billing embedded text. Resolution tokens: `low` (`~280`/page), `medium` default (`~560`/page), `high` (`~1,120`/page) ([Document Processing, 2026-12-18](https://aistudio.google.com/docs/document-processing)).
  - **Video processing (`2026-12-18`)**: Defaults to `"static"` (1 FPS fixed); supports explicit opt-in `"auto"` / `MediaProcessing.AUTO` (routes short clips statically, long videos agentically — up to `88%` token savings; stateless Interactions API `step_list` callers must replay `processing_call` and `processing_result` steps) ([Video Understanding, 2026-12-18](https://aistudio.google.com/docs/video-understanding); [AI Studio Changelog, 2026-12-18](https://aistudio.google.com/docs/changelog)).
  - **AI Studio caps**: `50 MB` per file, `1,000` PDF pages, `2,000` Office/ODF pages/slides, `50,000` cells per sheet ([Document Processing, 2026-12-18](https://aistudio.google.com/docs/document-processing)).
  - **Cloud caps** ([Cloud Hydrogen, verified 2026-12-25](https://docs.cloud.google.com/gemini-enterprise-agent-platform/models/gemini/4-hydrogen)): Total payload `500 MiB` compressed (`GenerateContent`), `256 MiB` compressed sync/stream (`Interactions API`), `9.75 MiB` uncompressed deferred (`background=True` and `store=True`); up to `100` distinct `gs://` URIs; `3,000` images and documents combined (up to `6,500` total files with plain text; `3,000` pages/file); `256 MB` inline / `2 GiB - 500 KiB` GCS; HTTP/HTTPS URL cap `15 MiB`.
  - **Unsupported capabilities**: Audio generation, image generation, Gemini Live API, fine-tuning, explicit context caching (`cachedContents` / `caches.create`).
- **Safety, Refusals & Prompt Injection (`2026-12-03`–`2026-12-18`)**:
  - Model Card notes unjustified refusals occur *"particularly for multimodal prompts"* ([Model Card](https://deepmind.google/models/model-cards/gemini-4-hydrogen/)).
  - Baseline numbers disclosed in the `2026-12-18` Helium comparison blog: Gray Swan Indirect Prompt Injection (IPI) Benchmark 2.0 attack success rate **`3.7%`** (vs. `1.3%` Helium), benign graduate-level science refusals **`6.3%`** (vs. `3.9%` Helium), internal coding shortcuts **`3.2%`** (vs. `1.2%` Helium) ([Google Blog, 2026-12-18](https://blog.google/innovation-and-ai/models-and-research/gemini-models/introducing-gemini-helium/)). Third-party replication: `Not verified`.
- **Consolidated SDK Version & Release Matrix**:

| Capability / Milestone | Python (`google-genai`) | JS/TS (`@google/genai`) | Go (`google.golang.org/genai`) | Java (`com.google.genai:google-genai`) | .NET | Notes |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| **`gemini-4-hydrogen` enum + `XHIGH`/`xhigh`** | `>= 3.3.0` | `>= 3.3.0` | `>= 1.78.0` | `>= 2.3.0` | `Not verified` | `v3.0.0` Py/JS, `v2.0.0` Java, `v1.78.0` Go also switched Dev API default `v1beta -> v1` ([py](https://github.com/googleapis/python-genai/releases), [js](https://github.com/googleapis/js-genai/releases), [go](https://github.com/googleapis/go-genai/releases), [java](https://github.com/googleapis/java-genai/releases)) |
| **Auto-continuation (`GenerateContent`)** | `>= 2.30.1` | `>= 2.29.1` | `>= 1.74.0` | `>= 1.77.0` | `>= 1.26.0` | Docs cite default enabled ([Long Decode GC](https://aistudio.google.com/docs/long-decode?generate-content=true)); note `python-genai v2.30.0` release note marked default disabled |
| **Auto-continuation (`Interactions API`)** | `>= 2.34.0` | `>= 2.32.0` | `>= 1.77.0` | `>= 1.80.0` | `>= 1.28.0` | Enabled by default ([Long Decode](https://aistudio.google.com/docs/long-decode)) |
| **`cache_control: {"mode": "off"}`** | [`v3.9.0` (2026-12-09)](https://github.com/googleapis/python-genai/releases/tag/v3.9.0) | [`v3.9.0` (2026-12-09)](https://github.com/googleapis/js-genai/releases/tag/v3.9.0) | [`v1.82.0` (2026-12-09)](https://github.com/googleapis/go-genai/releases/tag/v1.82.0) | [`v2.9.0` (2026-12-10)](https://github.com/googleapis/java-genai/releases/tag/v2.9.0) | `Not verified` | Pre-shipped for `2027-01-12` paid cache writes (§2.1) |
| **`MediaProcessing.AUTO` enum (`GenerateContent`)** | [`v3.10.0` (2026-12-15)](https://github.com/googleapis/python-genai/releases/tag/v3.10.0) | [`v3.10.0` (2026-12-15)](https://github.com/googleapis/js-genai/releases/tag/v3.10.0) | [`v1.83.0` (2026-12-15)](https://github.com/googleapis/go-genai/releases/tag/v1.83.0) | [`v2.10.0` (2026-12-15)](https://github.com/googleapis/java-genai/releases/tag/v2.10.0) | `Not verified` | Opt-in `"AUTO"` on Hydrogen |
| **Explicit `"auto"` video (`Interactions API`)** | [`v3.11.0` (2026-12-16)](https://github.com/googleapis/python-genai/releases/tag/v3.11.0) | [`v3.11.0` (2026-12-16)](https://github.com/googleapis/js-genai/releases/tag/v3.11.0) | [`v1.84.0` (2026-12-16)](https://github.com/googleapis/go-genai/releases/tag/v1.84.0) | [`v2.11.0` (2026-12-16)](https://github.com/googleapis/java-genai/releases/tag/v2.11.0) | `Not verified` | Opt-in `"processing": "auto"` on Hydrogen |
| **`gemini-helium` Interactions enum** | [`v3.12.0` (2026-12-18)](https://github.com/googleapis/python-genai/releases/tag/v3.12.0) | [`v3.12.0` (2026-12-18)](https://github.com/googleapis/js-genai/releases/tag/v3.12.0) | [`v1.85.0` (2026-12-18)](https://github.com/googleapis/go-genai/releases/tag/v1.85.0) | [`v2.12.0` (2026-12-18)](https://github.com/googleapis/java-genai/releases/tag/v2.12.0) | `Not verified` | Lineup migration reference |

### 1.2 `GenerateContent` vs. `Interactions API`, Long Decodes & Parameter Rules

- **Output Limits & Long-Decode Continuation**:
  - Single-hop foreground cap: **`65,536` tokens** for both streaming and non-streaming HTTP (`max_output_tokens` defaults to `65,536`). Remove legacy low caps (`8,192` or `< 32K`); lower `thinking_level` rather than starving `max_output_tokens` ([What's New](https://aistudio.google.com/docs/whats-new-gemini-4-hydrogen?generate-content=true); [Long Decode GC](https://aistudio.google.com/docs/long-decode?generate-content=true)).
  - **GenerateContent**: Stops with `finishReason: "CONTINUATION"` (+ `continuationToken`) at `65,536` or `"MAX_TOKENS"` at `maxOutputTokens`. Manual loops must resend the **original request payload identically + latest `continuationToken`** without appending partial output text ([API Ref](https://aistudio.google.com/api-reference/generate-content/generate-content)).
  - **Interactions API**: Returns `status: "requires_continuation"` + `continuation_token` (or `"incomplete"` at `max_output_tokens`). With `store=True`, pass `previous_interaction_id` + `continuation_token` and omit `input`; with `store=False`, resend the original `input` + `continuation_token` ([Long Decode](https://aistudio.google.com/docs/long-decode)).
  - `automatic_continuation` is enabled by default in current Google GenAI SDKs.
- **API Versioning (`v1` vs. `v1beta` vs. `v1beta1`)**:
  - **Gemini Developer API**: Exposes `v1` and `v1beta` (no `v1beta1`). Both support Interactions API, Webhooks API, Function Calling, Structured Outputs, Thinking, System Instructions, Code Execution, Search/Maps/URL Context/File Search, Computer Use, and MCP Servers Tool; `v1beta` is required for Live API, Speech/Audio Transcription, Agents API, and Explicit Context Caching ([API Versions](https://aistudio.google.com/api-reference/api-versions)).
  - **Google Cloud Agent Platform / Vertex AI**: Exposes `v1beta1` vs. `v1`. *Upstream doc conflict*: [Cloud Hydrogen Guide](https://docs.cloud.google.com/gemini-enterprise-agent-platform/models/guides/gemini-4-hydrogen) states `continuation_token` long decodes are supported on **both `v1` and `v1beta1`**, whereas [Cloud Hydrogen](https://docs.cloud.google.com/gemini-enterprise-agent-platform/models/gemini/4-hydrogen) still retains a known-issue note saying **`v1beta1` only**.
- **`GenerateContent` vs. `Interactions API`** ([Interactions Overview](https://aistudio.google.com/docs/interactions-overview); [Background Execution](https://aistudio.google.com/docs/background-execution)):
  - `GenerateContent` is stateless (client serializes/resends full history each turn).
  - `client.interactions.create(...)` defaults to `store=True` (retaining state `55` days Paid / `1` day Free on Developer API; `7` days on Cloud Agent Platform) so turns chain via `previous_interaction_id` (`tools`, `system_instruction`, and `generation_config` remain interaction-scoped and are still resent each turn).
  - `background=True` runs asynchronously up to `24` hours, with server-managed 64K continuation hops when `max_output_tokens > 65,536`.
  - `store=False` opts out of server-side conversation storage (disables `previous_interaction_id` and rejects `background=True` with `HTTP 400`), while **still using implicit caching including durable storage on Gemini 4 models**. Only projects with an approved **Zero Data Retention (ZDR)** exception remain on RAM-only caching ([Caching, 2026-12-11](https://aistudio.google.com/docs/caching)).
- **Parameter Validation**:
  - `temperature`, `top_p`, `top_k`: In-range custom values are silently ignored (`1.0` / `0.95` / `64` internal defaults on Cloud), **except on the Interactions API where `top_k` returns `HTTP 400`**; out-of-range values throw **`HTTP 400`** (as do `frequency_penalty`, `presence_penalty`, and `candidate_count > 1` on Cloud). Enforce determinism via `thinking_level`, explicit structure, and few-shot examples ([Prompting Strategies](https://aistudio.google.com/docs/prompting-strategies#model-parameters); [Cloud Hydrogen Guide](https://docs.cloud.google.com/gemini-enterprise-agent-platform/models/guides/gemini-4-hydrogen)).
  - `thinking_budget`: Developer API maps `thinking_budget` alone to the nearest `thinking_level` with a warning, and rejects both `thinking_budget` + `thinking_level` with **`HTTP 400`**; Cloud Agent Platform rejects `thinking_budget` with **`HTTP 400`** ([Thinking](https://aistudio.google.com/docs/thinking?generate-content=true); [Cloud Hydrogen Guide](https://docs.cloud.google.com/gemini-enterprise-agent-platform/models/guides/gemini-4-hydrogen)).
  - `thinking_level: MINIMAL`: Rejected with **`HTTP 400`** on both platforms (unlike `gemini-helium`).

### 1.3 `thinking_level` Mechanics, Benchmarks & `thoughtSignature`

- **Four Tiers & Always-On Reasoning**: Supports `low`, `medium`, `high` *(default)*, and `xhigh` (uppercase `LOW`/`MEDIUM`/`HIGH`/`XHIGH` in `GenerateContent` REST/protobuf schemas; lowercase in Interactions API). Reasoning cannot be disabled ([Thinking](https://aistudio.google.com/docs/thinking?generate-content=true)).
- **OpenAI Compatibility (`v1beta/openai/`, `2026-12-18` upstream doc change)**: As of `2026-12-03`, docs reported `minimal` and `low` mapping to `low`. As of **`2026-12-18`**, [OpenAI Compat](https://aistudio.google.com/docs/openai) states `reasoning_effort: "minimal"` returns **`400 INVALID_ARGUMENT`** on `gemini-4-hydrogen`, `gemini-4-carbon`, and `gemini-4-neon` (supported only on `gemini-helium`). `"none"` cannot disable reasoning; `reasoning_effort` cannot be combined with `extra_body.google.thinking_config`. Adapter lag on `xhigh`: [pi#12184](https://github.com/earendil-works/pi/issues/12184), [openclaw#198001](https://github.com/openclaw/openclaw/issues/198001).
- **Artificial Analysis Benchmarks — Original `v5.0.2` Snapshot (`2026-12-03`) & Live `v5.1.1` Re-Baseline (`2026-12-25`)** ([AA Hydrogen](https://artificialanalysis.ai/models/gemini-4-hydrogen)):
  - **TTFT** = Time to First Answer Token; **Omniscience** = AA-Omniscience v1.1 Accuracy / Hallucination Rate; **GDP PDF** = `gdpPdfAllPass`. Raw scores across `v5.0.2` and `v5.1.1` are **not** directly comparable; use the `v5.1.1` table below for apples-to-apples comparisons against `gemini-helium` ([AA Helium](https://artificialanalysis.ai/models/gemini-helium)).

**Original `v5.0.2` Snapshot (`2026-12-03`, 9-Eval Suite)**:

| Tier | Intelligence Index (Exact) | Cost / Eval Task | Time / Task | TTFT | Mean Output Speed | Output Tokens / Task *(Reas. + Ans.)* | Notes |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| **Hydrogen `low`** | `27` (`26.89`) | `$0.37` (`$0.367`) | `1.5 min` (`91.55 s`) | `6.98 s` | `154 tok/s` | `14,074` (`6,103` + `7,971`) | Fast routing; lowest reasoning depth |
| **Hydrogen `medium`** | `41` (`41.13`) | `$0.80` (`$0.798`) | `4.1 min` (`243.45 s`) | `12.51 s` | `162 tok/s` | `39,353` (`20,590` + `18,763`) | Balanced latency & cost |
| **Hydrogen `high`** *(default)* | `51` (`50.99`) | `$1.87` (`$1.873`) | `8.5 min` (`510.75 s`) | `17.76 s` | `166 tok/s` | `84,978` (`47,507` + `37,472`) | Default agentic tier |
| **Hydrogen `xhigh`** | `54` (`54.07`) | `$3.16` (`$3.160`) | `15.7 min` (`944.26 s`) | `44.04 s` | `164 tok/s` | `154,406` (`96,902` + `57,504`) | `304M` total index tokens (`4/4` verbosity); ~`1.85x` task time vs. `high` |

**Live `v5.1.1` Re-Baseline (`2026-12-25`, Apples-to-Apples vs. `gemini-helium`)**:

| Tier | Index (Exact) | Time / Task | Index Total Cost (USD) | Omniscience Acc / Halluc. | TerminalBench 4.1 | GDP PDF | Notes |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| **Hydrogen `low`** | `22` (`22.03`) | `1.46 min` (`87.3 s`) | `$306.53` | `46.23%` / `18.85%` | `6.57%` | `32.0%` | Lower hallucination rate than Helium `low` (`29.67%`) |
| **Hydrogen `medium`** | `36` (`36.39`) | `3.92 min` (`235.5 s`) | `$754.80` | `48.33%` / `12.45%` | `28.79%` | `41.8%` | Lower hallucination rate than Helium `medium` (`19.87%`) |
| **Hydrogen `high`** *(default)* | `47` (`47.27`) | `8.39 min` (`503.2 s`) | `$1,760.68` | `48.17%` / **`8.68%`** | `56.06%` | `41.8%` | Nearly half Helium `high`'s hallucination rate (`15.81%`) |
| **Hydrogen `xhigh`** | `51` (`50.89`) | `13.96 min` (`837.4 s`) | `$4,052.03` | `50.47%` / **`8.48%`** | `56.06%` | `38.0%` | Lower hallucination rate than Helium `xhigh` (`18.08%`) |

- **Vendor Cross-Comparison Benchmarks (`2026-12-18`)**: Arena's Agent Arena Index **`1,265`** at `xhigh` (vs. `1,284` Helium `xhigh`) ([Google Blog, 2026-12-18](https://blog.google/innovation-and-ai/models-and-research/gemini-models/introducing-gemini-helium/)); `GraphWalks 256k–1M BFS (F1)` **`58.5%`** (vs. `86.8%` Helium) ([Helium Model Card, 2026-12-18](https://deepmind.google/models/model-cards/gemini-helium/)).
- **`thoughtSignature` Round-Tripping & Bypass Caveats** ([Thought Signatures](https://aistudio.google.com/docs/thought-signatures?generate-content=true); [Cloud Thought Signatures](https://docs.cloud.google.com/gemini-enterprise-agent-platform/models/thinking/thought-signatures)):
  - Emitted on `candidates[0].content.parts[i]` as `thoughtSignature` (REST) / `thought_signature` (Python SDK); OpenAI compatibility exposes it at `tool_calls[0].extra_content.google.thought_signature`.
  - **Parallel `functionCall` rules**: Attached **only to the first `functionCall` part** (`FC1`). Omitting from `FC1`, duplicating onto `FC2`, or interleaving `FC1+sig, FR1, FC2, FR2` triggers **`HTTP 400`** (`INVALID_ARGUMENT`).
  - **Non-tool responses**: May appear on final part; omitting does not trigger `400`, though official docs warn performance may degrade.
  - **Bypass strings**: Developer API accepts `"context_engineering_is_the_way_to_go"` or `"skip_thought_signature_validator"`; **Vertex AI / Cloud Agent Platform accepts ONLY `"skip_thought_signature_validator"`** ([pydantic-ai#3881](https://github.com/pydantic/pydantic-ai/issues/3881)).
  - **Cross-model switching & accumulation**: `HIGH`/`XHIGH` thinking accumulates in context and counts toward `max_output_tokens`; changing `thinking_level` mid-session sits at Token 0 and invalidates 100% of the implicit cache. Community report (`200k+` channel leakage, unconfirmed officially): [Forum #202021](https://discuss.ai.google.dev/t/202021).

---

## Tier 2: Caching, Prompting, Structured Outputs & Tool-Call Reliability

### 2.1 Implicit Caching, `2027-01-12` Pricing Overhaul, Prompting & Structured Outputs

- **Explicit Caching Unsupported**: `cachedContents`, `caches.create`, and `cached_content` fail with `400 INVALID_ARGUMENT` ([Caching](https://aistudio.google.com/docs/caching); [Forum #200723](https://discuss.ai.google.dev/t/title-gemini-4-removes-explicit-context-caching-my-per-call-cost-goes-up-4x-with-no-way-to-control-it/200723)).
- **Implicit Caching Mechanics** ([Caching, 2026-12-11](https://aistudio.google.com/docs/caching); [Cloud Cache](https://docs.cloud.google.com/gemini-enterprise-agent-platform/models/context-cache/context-cache-overview)):
  - **Threshold & Discount**: Activates at **`4,096+` input tokens** (`95%` discount across all tiers: `$0.075` Standard vs. `$1.50` uncached).
  - **Exact Token-0 Serialization Order**: (1) Model config (`thinking_level` first) + generic JSON format instructions + server tools (`code_execution`, `google_search`, `url_context`, agentic video understanding); (2) **Tools & function declarations (BEFORE `system_instruction`)**: built-in (`file_search`, `google_maps`, `computer_use`) → `tool_search` & deferred tools (`defer_loading: true`, sorted alphabetically by `name`) → non-deferred custom functions (array order) → non-deferred MCP tools; (3) Developer `system_instruction`; (4) Conversation history + server-injected `response_schema`/`response_format`/grounding + latest user turn.
  - **`2,050`-Token Trailing Delta Rule**: Every turn recomputes a trailing **`2,050`-token** window at standard input rate; full-prefix caching only advances when a turn adds **`>= 2,050` tokens**.
  - **Durability & Observability**: Developer API RAM retention is best-effort up to `24h` (`store=False` opts out of conversation storage while still using implicit caching, including durable storage; only approved **ZDR** projects stay RAM-only). **`2026-12-11` doc update**: evicted Gemini 4 in-memory prefixes may persist in **encrypted SSD durable storage** up to `12 hours` from creation. Monitor via `usage_metadata.cached_content_token_count` (`generateContent`) or `usage.total_cached_tokens` (`Interactions API`).
- **`2027-01-12` Paid Cache Writes & TTL Control (All Gemini 4 Models)**:
  - **Developer API (`2026-12-11`)**: Starting `2027-01-12`, cache writes bill **`1.25x` base input** (`$1.875 / 1M` Standard) with a default **`5-minute` minimum TTL** for `0.05x` reads; **Batch API exempt initially**. Opt out via `cache_control: {"mode": "off"}` (SDKs in §1.1); **input-only and NOT inherited** across `previous_interaction_id` turns on the Interactions API ([AI Studio Changelog, 2026-12-11](https://aistudio.google.com/docs/changelog); [Caching, 2026-12-11](https://aistudio.google.com/docs/caching)).
  - **Cloud Agent Platform (`2026-12-25` verified)**: *"Starting on January 12, 2027, Gemini Hydrogen and later models support cache control features with TTL configuration... Cache writes are billed at 1.25x the standard input token price by default, and longer retention costs more"* ([Cloud Hydrogen](https://docs.cloud.google.com/gemini-enterprise-agent-platform/models/gemini/4-hydrogen)).
  - **Tool Retrieval Floor Caveat**: Deferring verbose tool schemas via [Tool Retrieval](https://aistudio.google.com/docs/tool-retrieval) (Preview) can shrink Turn-1 input below `4,096` tokens until later turns expand.
- **Official Prompting & Structured Output Rules** ([Prompting Strategies](https://aistudio.google.com/docs/prompting-strategies); [Structured Output](https://aistudio.google.com/docs/structured-output?generate-content=true); [Cloud Prompting Guide](https://docs.cloud.google.com/gemini-enterprise-agent-platform/models/thinking/prompting-guide)):
  - Use consistent delimiters (XML tags or Markdown headings), supply large context before instructions at the end (`<final_instruction>` + transition phrase), and pair formatting rules with few-shot examples. Both affirmative and negative rules are supported; CoT remains valid at extra thinking-token cost. Explicitly instruct parallel batching for independent reads/searches.
  - Use `thinking_level` for depth and `response_schema`/`response_json_schema`/`responseMimeType` (`response_format` in Interactions API) for structure. Keep `max_output_tokens` high so thinking does not truncate JSON. Structured Outputs + Tools supported in Preview (`validated` mode when combining built-in and custom functions) ([Tool Combination](https://aistudio.google.com/docs/tool-combination)). *(2,000+ line Markdown breaks traced to AI Studio Web UI renderer bug — [Forum #204789](https://discuss.ai.google.dev/t/google-ai-studio-markdown-rendering-failure-with-long-gemini-4-responses-code-blocks-and-formatting-break-after-2-000-lines/204789).)*

### 2.2 Function Calling, `NO_TOOL_CALL`, Recovery Hooks & Open Harness Issues

- **Gemini API `FinishReason` vs. Antigravity `NO_TOOL_CALL`**: `GenerateContent` returns `STOP`, `MAX_TOKENS`, `MALFORMED_FUNCTION_CALL`, `UNEXPECTED_TOOL_CALL`, `TOO_MANY_TOOL_CALLS`, `MISSING_THOUGHT_SIGNATURE`, `CONTINUATION`, etc.; Interactions API returns `status: "requires_action"`. **`NO_TOOL_CALL` is an Antigravity `Stop` hook `terminationReason`**, not a Gemini API `FinishReason` ([Antigravity Hooks](https://antigravity.google/docs/hooks/#stop)).
- **Documented Failure Modes & Mitigations**:
  - **Pre-tool structured text (`MALFORMED_FUNCTION_CALL`)**: Avoid XML/YAML/JSON (e.g., `<UPDATE>`) immediately before tool calls; use a dedicated `update()` tool call (preferred), Markdown `#` headers, or omit pre-tool text ([Function Calling](https://aistudio.google.com/docs/function-calling#workarounds-for-pre-tool-text-requirements)).
  - **Post-prose `NO_TOOL_CALL` (community reports)**: Hydrogen `xhigh` on Antigravity `v2.34.0`/`v2.35.0` dropping trailing tool calls after long Markdown prose ending in `:` ([Forum #204965](https://discuss.ai.google.dev/t/gemini-4-hydrogen-xhigh-frequently-drops-trailing-ask-question-tool-calls-after-long-markdown-prose-leaving-see-card-below-with-no-tool-call/204965)); ADK `load_skill` returning empty turns ([adk-python#6225](https://github.com/google/adk-python/issues/6225)).
  - **`FunctionCallingConfig` & Schema Complexity**: Parallel & sequential calls supported (`AUTO`, `ANY`, `NONE`, `VALIDATED`; `allowedFunctionNames` valid under `ANY`/`VALIDATED`). Over-complex schemas return `400 INVALID_ARGUMENT` — flatten objects, drop `minItems`/`maxItems`/numeric bounds, move constraints into `description` ([Simplifying Schemas](https://aistudio.google.com/docs/function-calling#simplifying-complex-schemas)).
  - **Harness Recovery Hooks**: **Antigravity**: no `AfterModel` hook; use `PostInvocation` (`injectSteps` + `terminationBehavior: "force_continue"`) or `Stop` (`{"decision": "continue", "reason": "..."}` on `NO_TOOL_CALL`). **Gemini CLI**: `AfterModel` runs per streaming chunk; turn-level retry uses **`AfterAgent`** (`decision: "deny"`, guarded by `stop_hook_active`) ([Gemini CLI Hooks](https://geminicli.com/docs/hooks/reference/)). **Google ADK**: `after_model_callback(callback_context, llm_response)` (`ReflectAndRetryToolPlugin` handles tool execution errors, not missing calls) ([ADK Callbacks](https://adk.dev/callbacks/types-of-callbacks/)).
- **Relevant Open Harness-Wide `antigravity-cli` Issues (`2026-12-20`–`2026-12-24`; unconfirmed officially)**:

| Issue | Date | Scope / Versions | Reported Failure Mode | Notes |
| :--- | :--- | :--- | :--- | :--- |
| [antigravity-cli#2819](https://github.com/google-antigravity/antigravity-cli/issues/2819) | `2026-12-24` | Harness-wide (Orchestrator) | Dual-model Plan/Execute switching incurs `9.9x` uncached input penalty at `<30s` gaps across `43k` turns | Feature request (Single-Model Mode) |
| [antigravity-cli#2798](https://github.com/google-antigravity/antigravity-cli/issues/2798) | `2026-12-23` | Harness-wide (`agy 1.6.2`, Linux) | `streamGenerateContent` stalls until `5m0s` idle timeout; retry succeeds in seconds | Streaming stall |
| [antigravity-cli#2761](https://github.com/google-antigravity/antigravity-cli/issues/2761) | `2026-12-21` | Harness-wide (`agy 1.6.1`, `/swarm`) | Per-worker Conversation ID in `system_instruction` causes `0%` fork cache hits; native swarm workers bypass `PreToolUse` hooks | Swarm cache/hook bug |
| [antigravity-cli#2721](https://github.com/google-antigravity/antigravity-cli/issues/2721) | `2026-12-20` | Harness-wide (`agy 1.6.1`) | `0%` cache hits across 4 consecutive turns despite byte-identical prefix (`100–325 ms` gaps) | Cache miss |

---

## Tier 3: Google Antigravity & T3 Code Harness Mechanics

### 3.1 Architecture, Discovery, Budgets, Controls & Recent Releases

| Dimension | Claude Code | Google Antigravity | Notes |
| :--- | :--- | :--- | :--- |
| **Core Paradigm** | Terminal-first CLI (`claude`) with headless/CI support ([Settings](https://code.claude.com/docs/en/settings)). | IDE (Editor + Manager) + App (`v2.24.0+` `/compact`; `v2.25.0+` plugin sidebar badges; `v2.28.0+` built-in browser) + Go CLI (`agy`) + Python SDK ([Overview](https://antigravity.google/docs/overview/); [Changelog](https://antigravity.google/docs/changelog)). | `"agy Harness inbuilt documentation"` |
| **Orchestration** | `Agent` tool (`>= 20` default concurrent via `CLAUDE_CODE_MAX_CONCURRENT_SUBAGENTS`). | `invoke_subagent` (`inherit`/`share`/`branch`), transient `define_subagent`, `/swarm` pools, browser subagent (App `v2.28.0+` built-in browser; `chrome-devtools-mcp` on CLI/IDE/Enterprise). | [Subagents](https://antigravity.google/docs/subagents/); [Swarm](https://antigravity.google/docs/swarm/) |
| **Rules & Skills** | `CLAUDE.md`, `AGENTS.md`, `.claude/rules/`, `MEMORY.md` (`200` lines / `25 KB`); `.claude/skills/`. | `.agents/` (compat `.agent/`, `_agents/`, `_agent/`) CWD→`.git`, `.gemini/skills/`, `~/.gemini/config/`, `~/.gemini/AGENTS.md`/`GEMINI.md`; modular `.agents/rules/*.md` use YAML `always_on`, `glob`+`globs:`, or `manual`. | Priority: Workspace Project > Workspace Declared > Global > Built-in > Global Declared |
| **Hooks** | `settings.json` (`SessionStart`, `PreToolUse`, `PostToolUse`, `Stop`, `PreCompact`, `PostCompact`, etc.). | `.agents/hooks.json`, `~/.gemini/config/hooks.json`, `<plugin>/hooks.json`: `SessionStart`, `PreToolUse`, `PostToolUse`, `PreInvocation`, `PostInvocation`, `Stop` (`continuationActive` boolean loop guard); `type: "command"` only (`30s` timeout, camelCase JSON). | No `PreCompact`/`PostCompact`; `stop_hook_active` is Gemini CLI only |

- **Compaction, Budgets, Sandboxing & Controls**:
  - **Compaction Clamp & Override**: `GetCheckpointConfig` clamps default auto-compaction to **`256,000` tokens (`0x3E800`)** ([Issue #878](https://github.com/google-antigravity/antigravity-cli/issues/878); [#1245](https://github.com/google-antigravity/antigravity-cli/issues/1245); [#1432](https://github.com/google-antigravity/antigravity-cli/issues/1432)). `CLI v1.5.15` (`2026-11-23`) exposed threshold in `/context` and fixed `AGY_CLI_AUTO_COMPACT_OVERRIDE` (`700000`, `800K`, `0.5M`, `80%`). Manual-only compaction setting remains unimplemented ([Forum #187572](https://discuss.ai.google.dev/t/req-remove-antigravity-automatic-compact-let-us-do-it-instead/187572)).
  - **Budgets**: Rules truncate at `24 KB` (`24,000` B) with a `20,000`-token aggregate budget (over-budget demotes to path pointers). Skills/subagents/workflows/MCP share a separate `20,000`-token customization budget; preloaded skill bodies cap at `24 KB`, while `read_file` caps at `800` lines / `45 KiB` (`46,080` B). *(Claude Code re-attaches `5,000` tok/skill up to `25,000` tok post-compaction.)*
  - **Google ADK `EventsCompactionConfig`**: Prioritized token-based (`token_threshold`, `event_retention_size`) and sliding-window (`compaction_interval`, `overlap_size`) compaction ([ADK Compaction](https://adk.dev/context/compaction/)).
  - **OS Sandboxing**: Linux Namespaces, macOS `sandbox-exec` Seatbelt (`SBPL`), Windows `AppContainer`. App defaults ON; CLI `enableTerminalSandbox` defaults `false`, while `agentMode` defaults to `"auto"` where supported (`--sandbox` / `enableTerminalSandbox: true` / `--mode=auto` auto-enables it) ([Sandbox](https://antigravity.google/docs/sandbox/)).
  - **Controls & Daemons**: `/context` (CLI-only), `/compact [message]`, `/rewind` / `/undo`, `IsDaemon: true` on `run_command` for long-lived servers.
- **Recent Antigravity Releases (`2026-12-10`–`2026-12-24`)**:
  - **`2026-12-10` (`CLI v1.5.28`)**: `agy login`/`agy logout`, OSC `9;4` progress indicators, opt-in Usage Indicators in `/config`, dynamic Enterprise/Cloud Orchestrator selection ([Antigravity Changelog, 2026-12-10](https://antigravity.google/docs/changelog)).
  - **`2026-12-12` (`CLI v1.5.30`)**: Bundled Python fallback for local MCP servers in first-party/org plugins; rounded Context-window percentage aligned with auto-compact ([Antigravity Changelog, 2026-12-12](https://antigravity.google/docs/changelog)).
  - **`2026-12-17` (`App v2.42.0`)**: Sectioned settings, browser picker Add to Chat, and image pinch zoom ([Antigravity Changelog, 2026-12-17](https://antigravity.google/docs/changelog)).
  - **`2026-12-18` (Model Launch)**: Rolled out `Gemini Helium` across all plans (`Low`/`Medium`/`High`/`Extra`, no `minimal`) ([Antigravity Changelog, 2026-12-18](https://antigravity.google/docs/changelog)).
  - **`2026-12-24` (`App v2.43.1`)**: Latest App release on public changelog ([Antigravity Changelog, 2026-12-24](https://antigravity.google/docs/changelog)). *(`agy 1.6.0`–`1.6.2` CLI entries are `Not verified` — public CLI changelog stops at `v1.5.30`.)*

### 3.2 T3 Code Integration Status (`pingdotgg/t3code`)

T3 Code's offline `model-manifest.json` baseline (`2026-12-02`) is in [t3-code-orchestration.md](t3-code-orchestration.md#L57). Open Dec 2026 PRs:
- [PR #59455](https://github.com/pingdotgg/t3code/pull/59455) (`2026-12-18`, **open / unmerged**): Adds `gemini-helium` to bundled Antigravity model manifest and `antigravityUsageReader.ts`.
- [PR #59733](https://github.com/pingdotgg/t3code/pull/59733) (`2026-12-18`, **open / unmerged**): Fixes missing `currentValue` default-thinking learning for newly added models on existing accounts.
- Latest nightly inspected ([`v0.1.18-nightly.20261225.6761`, 2026-12-25](https://github.com/pingdotgg/t3code/releases/tag/v0.1.18-nightly.20261225.6761)): No mention of `gemini-helium`; release inclusion `Not verified` (pending).

---

## Search-Scope Evidence & Unverified Gaps (`2026-12-25`)

| Topic | Status | Source / Scope Checked | Notes |
| :--- | :--- | :--- | :--- |
| Static interactive RPM/TPM/RPD | `Unknown` | [Rate Limits](https://aistudio.google.com/docs/rate-limits) | Project-specific in AI Studio |
| `.NET` SDK release tags for Dec 2026 features | `Not verified` | GitHub API checked Python/JS/Go/Java only | `long-decode.md` confirms `.NET >= 1.28.0` (Interactions) & `>= 1.26.0` (`GenerateContent`); default-`"auto"` floor is `>= 2.6.0` |
| AA `v5.0.2` historical snapshot (`2026-12-03`) & `v5.1.1` `TTFT`/`output` splits | `Not verified` | [AA Hydrogen, 2026-12-25](https://artificialanalysis.ai/models/gemini-4-hydrogen) | Live page is now `v5.1.1` (index total USD cost populated above) |
| Third-party replication of `2026-12-18` safety/IPI metrics | `Not verified` | [Google Blog, 2026-12-18](https://blog.google/innovation-and-ai/models-and-research/gemini-models/introducing-gemini-helium/) | Vendor-reported only |
| `agy 1.6.0`–`1.6.2` official CLI changelog entries | `Not verified` | [Antigravity Changelog, 2026-12-24](https://antigravity.google/docs/changelog) | CLI stops at `v1.5.30` (`2026-12-12`); `App v2.42.0` (`2026-12-17`) & `v2.43.1` (`2026-12-24`) are live |
| T3 Code `gemini-helium` release inclusion | `Not verified` (pending) | [`v0.1.18-nightly.20261225.6761`, 2026-12-25](https://github.com/pingdotgg/t3code/releases/tag/v0.1.18-nightly.20261225.6761) | PRs `#59455` & `#59733` open |
