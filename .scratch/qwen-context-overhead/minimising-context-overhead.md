# Minimising Claude Code's context overhead as a harness for Qwen 3.8

Research date: 2026-08-20. Companion to `.scratch/claude-code-config-research/claude-code-configuration.md` (the general configuration reference, v2.1.214-era); this doc covers only what matters when Claude Code fronts a Qwen backend and every lever that shrinks the harness's fixed per-request context. Sources are cited inline; a full list is at the bottom.

---

## 0. What "Qwen 3.8" is, and how much this matters per variant

As of August 2026 "Qwen 3.8" most plausibly means the **Qwen3.8 generation**, not Qwen3-8B:

| Model | Released | Context | Notes |
| --- | --- | --- | --- |
| **Qwen3.8-Max** | 2026-08-03 (previewed at WAIC 2026-07-19) | ~1M (reported 983,616) / 131K max output | 2.4T-param MoE, ~95B active. Hosted on DashScope/Model Studio with a **native Anthropic-protocol endpoint**. Open weights published mid-August. |
| **Qwen3.8-27B** | 2026-08-13/14 (HF, Apache 2.0) | **262,144 native → 1M** (YaRN-style) | ~27B dense + vision, hybrid Gated DeltaNet/Gated Attention, thinking on by default with a `reasoning_effort` dial. Marketed as "the local Claude Code replacement". |
| Qwen3-8B (the older reading) | Apr 2025 | **32K native / 131K with YaRN** | YaRN is static — enabling it taxes short-prompt quality. |

(Qwen3.8 generation specs rest partly on OpenRouter/VentureBeat/secondary blogs; `Qwen/Qwen3.8-27B` on Hugging Face and llama.cpp discussion #27281 corroborate the 27B. Treat exact Max figures as approximately reported.)

**Why the variant matters:** Claude Code's fixed harness overhead is ~18–31K tokens (see §1). Against Qwen3.8-27B's 262K window that's 7–12% — annoying, mostly a cache/latency/quality concern. Against Qwen3-8B's 32K native window it is **60–95% of the entire context before the first user word** — the harness must be aggressively stripped or the session is dead on arrival. Both cases benefit from the same levers; the 8B case requires nearly all of them.

---

## 1. What Claude Code injects per request, with measured numbers

Claude Code sends the fully assembled context on every request (prompt-cached after the first — but note §7: local servers usually lose that cache). Components and real measurements:

| Component | Tokens | Source |
| --- | --- | --- |
| System prompt text | ~2,300–4,200 (varies with conditional sections) | official context-window sim (~4,200); aihero.dev (2.3–3.6K); jdhodges `/context` (~3.2K) |
| **Built-in tool definitions (27 tools)** | **~11,600–17,000** — the largest fixed block | jdhodges (~11.6K); aihero.dev (14–17K); Piebald-AI system-prompt tracker (27 tool descriptions, v2.1.235) |
| Environment info block | ~280 | context-window sim |
| Git status/instructions block | included in prompt; removable (§3) | settings docs (`includeGitInstructions`) |
| CLAUDE.md memory (user + project) | linear in file size (sim: 320 + 1,800) | context-window sim |
| Auto memory (MEMORY.md) | ~680 (first 200 lines / 25KB) | context-window sim |
| Skills listing | ~450 default; budgeted at 1% of window | context-window sim; skills docs |
| MCP tools | ~120 (names only, deferred) … **~42,000** (GitHub MCP loaded upfront) | mcp docs; getunblocked.com |
| Attribution block | small but cache-hostile off first-party (§7) | llm-gateway-protocol docs |

Totals observed: **~18K fixed** in a plain session (system prompt + tools); GitHub issue #52979 measured **~31K input tokens for the prompt "hi"** on v2.1.119 with a typical config. Each MCP server loaded upfront adds ~3–18K more; community measurement of the local-model case ("Why Claude Code Sends Huge Prompts to Local Models", mykolaaleksandrov.dev) cut the per-request payload **73%** by stripping tools and prompt sections.

**Measuring your own overhead:** `/context [all]` shows a per-category breakdown (System prompt / System tools / MCP tools / Custom agents / Memory files / Skills / Messages / free space + autocompact buffer). `/doctor` ranks unused skills/MCP/plugins against their context cost. `/usage` attributes spend. Measure before and after every change below.

---

## 2. Lever 1 — strip built-in tool definitions (biggest win, ~5–10K)

- **Bare-name permission denies remove the tool schema from the request entirely** (current permissions docs: "a bare tool name like `Bash` removes the tool from Claude's context entirely"; scoped rules like `Bash(rm *)` keep the schema and only block calls). Historically denied tools still consumed context (issue #30480) — current docs describe true removal; zenn.dev/sqer confirmed the `/context` System-tools number drops per denied tool.
- Same semantics via `--disallowedTools "WebSearch,WebFetch,Task,NotebookEdit,..."`.
- **`--tools "Bash,Read,Edit,Write,Glob,Grep"`** restricts the built-in tool surface directly (`""` disables all, `"default"` restores). Note `--allowedTools` does *not* restrict — it only auto-approves.
- Candidates to drop for a Qwen backend: `WebSearch` (unavailable off first-party anyway), `WebFetch`, `Task`/`Agent` subagents (each subagent re-pays the whole harness overhead in its own window — on a 32K model, subagents are unaffordable; also `CLAUDE_CODE_DISABLE_EXPLORE_PLAN_AGENTS=1`), `NotebookEdit`, `TodoWrite`/Task-list tools (`CLAUDE_CODE_ENABLE_TASKS=0` reverts to the smaller TodoWrite), artifact/advisor tools (`CLAUDE_CODE_DISABLE_ARTIFACT`, `CLAUDE_CODE_DISABLE_ADVISOR_TOOL`).
- Fewer tools also helps the *model*, not just the window: small Qwen models measurably confuse large tool schemas and emit malformed tool-call JSON (§8).

## 3. Lever 2 — shrink the system prompt text (~2–4K)

Ranked from least to most invasive:

1. **`includeGitInstructions: false`** (settings) / `CLAUDE_CODE_DISABLE_GIT_INSTRUCTIONS=1` — drops the built-in commit/PR workflow *and the git status snapshot*. Supply a two-line replacement in CLAUDE.md if needed.
2. **Output style** — a custom output style *replaces* the software-engineering-instructions section of the prompt with your (shorter) text. Without `keep-coding-instructions: true` the stock coding guidance is gone; write a compact Qwen-appropriate replacement.
3. **`CLAUDE_CODE_SIMPLE_SYSTEM_PROMPT=1`** (v2.1.181+) — documented precisely for "gateway or local model setups": strips the prompt to roughly identity + cwd + date. Tool *definitions* still load (handle via §2). The model gets no built-in tool guidance — small models may actually behave better with a short, explicit prompt you control than with 4K of Claude-tuned instructions they weren't trained on.
4. **`--system-prompt-file`** — full replacement. Recommended end-state for Qwen3-8B: a hand-written ~500-token prompt covering the tool-use loop and edit discipline in wording Qwen was trained on.
5. `--exclude-dynamic-system-prompt-sections` moves per-machine sections into the first user message — **no token savings**, but it stabilises the cache prefix (see §7).

## 4. Lever 3 — MCP: don't load it (0 vs 3–42K)

- **Critical Qwen-specific caveat:** MCP **tool search/deferral does not apply on a non-first-party `ANTHROPIC_BASE_URL`** — deferral falls back to loading everything upfront, and re-enabling (`ENABLE_TOOL_SEARCH=true`) requires the backend to support/forward `tool_reference` (Sonnet 4.5+-class feature; Qwen backends don't). So on a Qwen backend, **every configured MCP server's full schemas load into every request**. The GitHub MCP server alone is ~42K tokens — more than Qwen3-8B's whole native window.
- Therefore: run with **no MCP servers**, or `--strict-mcp-config --mcp-config <minimal.json>` to load only an explicitly chosen minimal set; disable stragglers via `disabledMcpjsonServers` / the `/mcp` toggle; `disableClaudeAiConnectors: true`.
- If an MCP server is genuinely needed, cap its result sizes: `MAX_MCP_OUTPUT_TOKENS` (default 25,000 — consider 4,000–8,000 on a 32K window).

## 5. Lever 4 — memory, skills, plugins

- Keep project `CLAUDE.md` brutally short — it's a linear per-request multiplier. `claudeMdExcludes` skips globs; `CLAUDE_CODE_DISABLE_CLAUDE_MDS=1` drops all memory files.
- Auto memory: `CLAUDE_CODE_DISABLE_AUTO_MEMORY=1` (~680 tokens + churn).
- Skills listing is budgeted at 1% of the *assumed* window — and bug #57941 computes it against a fixed ~200K baseline, so on a small real window it overshoots proportionally. Shrink with `skillListingBudgetFraction` (e.g. `0.002`), `SLASH_COMMAND_TOOL_CHAR_BUDGET` (fixed char cap), `skillListingMaxDescChars`, `skillOverrides: {"name": "off" | "name-only"}`, `disable-model-invocation: true` frontmatter (skill stays fully out of context until `/name`), `disableBundledSkills: true`.
- **`--bare`** (= `CLAUDE_CODE_SIMPLE`) skips auto-discovery of hooks, skills, plugins, MCP, auto memory, and CLAUDE.md in one flag, leaving Bash + file read/edit tools — the intended "minimal harness" mode and the docs-recommended mode for scripted/`-p` use. Caveat: it never reads OAuth credentials — fine here, since a Qwen backend uses `ANTHROPIC_AUTH_TOKEN`/`ANTHROPIC_API_KEY` anyway. Re-add pieces selectively (`--append-system-prompt-file`, `--mcp-config`, `--settings`).

## 6. Lever 5 — kill sidecar traffic and thinking overhead

- **Ghost Haiku traffic**: with `ANTHROPIC_BASE_URL` set, Claude Code's background housekeeping (terminal titles, classification, etc.) hits the same server — one measurement found 37 small-model requests before the first real inference, enough to flood a single-user llama.cpp instance ("The Ghost in the CLI", dev.to). Mitigate: map `ANTHROPIC_DEFAULT_HAIKU_MODEL` to a small local model (e.g. a 1.7B Qwen) — `ANTHROPIC_SMALL_FAST_MODEL` is deprecated; `CLAUDE_CODE_DISABLE_TERMINAL_TITLE=1`; `CLAUDE_CODE_DISABLE_NONESSENTIAL_TRAFFIC=1`.
- **Thinking**: Qwen reasoning models emit inline `<think>` text that Claude Code renders/relays badly unless the proxy rewrites it into Anthropic thinking blocks (LiteLLM does). Simplest: disable — `MAX_THINKING_TOKENS=0` (omits the `thinking` param on third-party providers), `DISABLE_INTERLEAVED_THINKING=1`, `CLAUDE_CODE_DISABLE_THINKING=1`; on Qwen3.8, alternatively use its native `reasoning_effort` dial server-side. Disabling also stops thinking tokens eating the small window.
- **Beta headers**: `CLAUDE_CODE_DISABLE_EXPERIMENTAL_BETAS=1` strips Anthropic-specific beta headers/schema fields (`defer_loading` etc.) that non-Anthropic endpoints 400 on. Known leaky: issues #20031, #22893, #30926 document betas still slipping through in some versions — if the backend rejects requests, check the actual headers, and pin a Claude Code version known to behave.
- `CLAUDE_CODE_DISABLE_NONSTREAMING_FALLBACK=1` appears in community local-model configs to stop duplicate-request retries against servers that mishandle the fallback (weakly sourced; harmless).

## 7. Lever 6 — context accounting and cache behaviour on the Qwen side

- **Tell Claude Code the real window**: `CLAUDE_CODE_MAX_CONTEXT_TOKENS` sets the assumed window for unrecognized model IDs (e.g. `32768` for stock Qwen3-8B, `262144` for Qwen3.8-27B). Without it, Claude Code assumes a Claude-sized window and **never auto-compacts** — sessions die on hard overflow instead (ollama #15316). Pair with `CLAUDE_CODE_AUTO_COMPACT_WINDOW` / `CLAUDE_AUTOCOMPACT_PCT_OVERRIDE` (compact earlier, e.g. `70`).
- **Tokenizer mismatch**: Claude Code's client-side counting assumes Anthropic tokenization; Qwen's BPE counts differ enough that "just fits" becomes a context-length 400. Leave 20–30% headroom in the window/output settings. Newer Anthropic-compatible servers (llama.cpp, vLLM) implement `/v1/messages/count_tokens` with the model's own tokenizer, which makes explicit counts accurate — prefer server builds that have it (older ones 404'd and Claude Code handled it badly).
- **Output cap**: `CLAUDE_CODE_MAX_OUTPUT_TOKENS` at or below the backend's real output limit (65,536 on Qwen API tiers; much lower sensible locally, e.g. 8192).
- **KV-cache preservation** (local speed, not tokens): Claude Code prepends an attribution block that first-party strips server-side but every other host receives; pre-v2.1.181 it changed per request and nuked prefix caches (measured up to ~90% slowdown on llama.cpp). Set `CLAUDE_CODE_ATTRIBUTION_HEADER=0`, add `--exclude-dynamic-system-prompt-sections`, and ensure prefix caching is on server-side (llama.cpp default; vLLM `--enable-prefix-caching`).
- Skip pointless spend: `DISABLE_PROMPT_CACHING=1` (Anthropic cache-control blocks mean nothing to most local servers; some 400 on them), `DISABLE_TELEMETRY=1`, `DISABLE_ERROR_REPORTING=1`.

## 8. Plumbing: how to connect Qwen at all

- **Hosted (Qwen3.8-Max / qwen3-coder-plus)**: DashScope/Model Studio expose native Anthropic-protocol endpoints — `ANTHROPIC_BASE_URL=https://coding-intl.dashscope.aliyuncs.com/apps/anthropic` (Coding Plan intl; Beijing `https://dashscope.aliyuncs.com/apps/anthropic`; Token Plan has its own host — don't mix plan keys/URLs, it's the common 401), `ANTHROPIC_AUTH_TOKEN=<key>`, `ANTHROPIC_MODEL=qwen3.8-max`, and map `ANTHROPIC_DEFAULT_HAIKU_MODEL`/`_SONNET_`/`_OPUS_` to Qwen tiers.
- **Local, native `/v1/messages`** (no translation proxy needed now):
  - **llama.cpp** `llama-server` (PR #17570): `/v1/messages` + `count_tokens` + tool use (start with `--jinja`). Qwen3.8-specific gotcha: Claude Code can produce two system messages after conversion, tripping Qwen3.8's strict "system must be first" chat template — extract the GGUF template (`curl localhost:8080/props | jq -r .chat_template`), patch it to tolerate later system messages, launch with `--chat-template-file` (discussion #27281).
  - **vLLM**: `/v1/messages` + `count_tokens` (`vllm.entrypoints.anthropic`; official Claude Code docs page).
  - **Ollama v0.14+**: native Anthropic compatibility; `ANTHROPIC_BASE_URL=http://localhost:11434`, `ANTHROPIC_AUTH_TOKEN=ollama`. Raise the model context (`num_ctx`) — Ollama's small default overflows on the harness alone; ≥32K minimum, 64K+ recommended.
  - **MTPLX** (youssofal/MTPLX; Mac app + CLI, MLX-based): serves an **Anthropic-compatible `/v1/messages`** with streaming and tool calls in both styles, plus OpenAI endpoints, `/health`, `/metrics`. Its differentiator is native **multi-token-prediction speculative decoding** on Apple Silicon (Qwen 3.5/3.6/3.8 ship MTP heads; ~1.6–2.2× decode speedup, bit-identical output, automatic — `--no-mtp` to disable, `mtplx tune` to calibrate) — valuable for agentic loops, which are decode-heavy. Model catalog includes **Qwen 3.8 27B** (4-bit "Optimized Speed" / 8-bit "Optimized Quality"; 32 GB+ RAM recommended; 16 GB runs Qwen 3.5 4B/9B). Install: Mac app DMG or `brew install youssofal/mtplx/mtplx`; run `mtplx serve --port 8000`. Caveats: default per-model **context/response cap is 32,768** — raise it in the model settings or the harness barely fits (§1); `count_tokens` is not documented; it has its own warm-prefix session bank + SSD session cache (so keep the request prefix stable per §7, and set `DISABLE_PROMPT_CACHING=1` since Anthropic `cache_control` blocks mean nothing to it); whether it converts Qwen `<think>` output into Anthropic thinking blocks is undocumented — start with thinking disabled (§6) and test.
- **Translation proxies** when the backend is OpenAI-format only: **claude-code-router** (per-class routing default/background/think/longContext; `maxtoken` clamp; `enhancetool` transformer adds error tolerance for malformed tool-call JSON — written for exactly the small-Qwen failure mode) or **LiteLLM** (Anthropic front → 100+ backends; rewrites inline `<think>` into thinking blocks; pin a clean release — 1.82.7/1.82.8 on PyPI shipped credential-stealing malware).
- Put the env in `~/.claude/settings.json`'s `env` block rather than the shell so background/subagent processes inherit it (settings-`env` beats a shell export).
- **Alternative worth naming**: QwenLM/qwen-code (Gemini-CLI fork tuned to Qwen's tool-call format) sidesteps the whole problem — smaller harness, native parser. The free OAuth tier was discontinued 2026-04-15; it now needs a Model Studio plan. If the goal is "agentic coding on Qwen" rather than "Claude Code specifically", benchmark it before investing in trimming.
- Community capability floor: 8B is marginal in Claude Code's loop (schema confusion, drift), 14B a meaningful step, Qwen3-Coder-30B-A3B the common "actually works" floor, **Qwen3.8-27B now pitched as the first comfortable local backend**.

---

## 9. Recipes

### A. Qwen3.8-27B local (llama.cpp or vLLM, 262K window) — moderate trim

Overhead is affordable; optimise for cache stability, sidecar traffic, and model compatibility.

```jsonc
// ~/.claude/settings.json (env block excerpt)
{
  "env": {
    "ANTHROPIC_BASE_URL": "http://127.0.0.1:8080",
    "ANTHROPIC_AUTH_TOKEN": "local",
    "ANTHROPIC_MODEL": "qwen3.8-27b",
    "ANTHROPIC_DEFAULT_HAIKU_MODEL": "qwen3-1.7b",       // or same model if single-server
    "CLAUDE_CODE_MAX_CONTEXT_TOKENS": "262144",
    "CLAUDE_CODE_AUTO_COMPACT_WINDOW": "200000",
    "CLAUDE_CODE_MAX_OUTPUT_TOKENS": "16384",
    "CLAUDE_CODE_DISABLE_EXPERIMENTAL_BETAS": "1",
    "CLAUDE_CODE_ATTRIBUTION_HEADER": "0",
    "MAX_THINKING_TOKENS": "0",
    "DISABLE_INTERLEAVED_THINKING": "1",
    "DISABLE_PROMPT_CACHING": "1",
    "CLAUDE_CODE_DISABLE_TERMINAL_TITLE": "1",
    "CLAUDE_CODE_DISABLE_NONESSENTIAL_TRAFFIC": "1"
  },
  "includeGitInstructions": false,
  "permissions": { "deny": ["WebSearch", "WebFetch"] }
}
```

Launch: `claude --strict-mcp-config --exclude-dynamic-system-prompt-sections`. Patch the Qwen3.8 chat template for llama.cpp (§8). Keep subagents only if you accept each one re-paying ~18K in its own window.

### B. Qwen3-8B at 32K native — maximum strip

The harness must fit in a few K. Combine everything:

```bash
claude --bare -p \
  --tools "Bash,Read,Edit,Write,Glob,Grep" \
  --system-prompt-file ~/qwen-harness-prompt.md \   # ~500 tokens, Qwen-idiom tool guidance
  --strict-mcp-config
```

plus the env from recipe A with `CLAUDE_CODE_MAX_CONTEXT_TOKENS=32768`, `CLAUDE_CODE_AUTO_COMPACT_WINDOW=32768` (min is 100000 — see caveat below), `CLAUDE_AUTOCOMPACT_PCT_OVERRIDE=60`, `CLAUDE_CODE_MAX_OUTPUT_TOKENS=4096`, `CLAUDE_CODE_DISABLE_CLAUDE_MDS=1`, `CLAUDE_CODE_DISABLE_AUTO_MEMORY=1`, `MAX_MCP_OUTPUT_TOKENS=4000`, `BASH_MAX_OUTPUT_LENGTH=8000`, `CLAUDE_CODE_FILE_READ_MAX_OUTPUT_TOKENS=4000`, `TASK_MAX_OUTPUT_LENGTH=8000`.

Caveats: `CLAUDE_CODE_AUTO_COMPACT_WINDOW` documents a 100K floor — at a real 32K window, compaction management may need YaRN (131K, with its short-prompt quality tax) or aggressive `CLAUDE_AUTOCOMPACT_PCT_OVERRIDE` against a declared 131K. Honestly: at 32K the ergonomic answer is short sessions + `/clear` discipline, or a bigger model. Expected result of the strip: harness overhead down from ~18–31K to roughly 2–4K (tool schemas for 6 tools + minimal prompt) — in line with the 73% payload reduction measured by the mykolaaleksandrov.dev investigation.

### C. Qwen3.8-Max hosted (DashScope) — light trim

1M window: overhead is negligible as tokens, but still billed every request and still confuses nothing — apply §6 (thinking/betas) and the endpoint mapping from §8; keep MCP lean since deferral is off; leave the rest stock.

### D. Agent SDK instead of the CLI

For programmatic use, `claude-agent-sdk` is the cleanest minimal harness: **its default system prompt is already minimal** (tool-calling only — unlike `claude -p`, which uses the full prompt), `tools:` restricts built-in definitions at the schema level, MCP loads only what you pass, and `settingSources: []` loads no CLAUDE.md/output styles. Equivalent CLI shorthand: `claude --bare -p`.

---

## 10. Variant: keeping web fetch and the Chrome DevTools MCP

When the workflow needs web access and browser control, the levers change but the approach doesn't: keep the capability, strip everything around it.

**Web fetch — cheap to keep, so keep it.**

- `WebFetch` is a *client-side* tool: Claude Code fetches the URL itself, converts to markdown, and digests it with the small-fast-model slot. It works fine on a Qwen backend — just remove it from the deny list. Its schema is a few hundred tokens, not thousands. Two knobs: the digestion calls route to `ANTHROPIC_DEFAULT_HAIKU_MODEL` (map it to a small Qwen or the main model, or those requests fail); `skipWebFetchPreflight: true` skips the domain-safety pre-check for restricted networks.
- `WebSearch` is different: it's an Anthropic *server-side* tool (already unavailable on Bedrock per the docs) and will not work through a Qwen endpoint — keep it denied; its schema is dead weight. If search is needed, WebFetch against a search page or a single lightweight search MCP (Brave/Tavily, ~1 tool) is the substitute.

**Chrome DevTools MCP — the official server (ChromeDevTools/chrome-devtools-mcp) now exposes 67 tools across 11 categories.** Loaded whole on a Qwen backend (where schema deferral is off, §4) that is easily 15–20K+ tokens of schemas per request — the generic measurement is "up to ~18K per MCP server" and this is one of the largest. Three layers of mitigation, in order:

1. **Server-side category flags** — the server ships its own trimming: `--categoryPerformance=false --categoryNetwork=false --categoryEmulation=false` (Extensions/PWA/WebMCP/third-party are off by default), and a **`--slim` mode that exposes only 3 tools** (navigate, evaluate script, screenshot). Start from `--slim` and add categories only when a task demands them.
2. **Client-side bare-name denies** for finer grain: `"deny": ["mcp__chrome-devtools__take_heap_snapshot", ...]` removes individual schemas (same removal semantics as built-ins, §2). Useful when a category is mostly needed but one or two tools return giant payloads.
3. **Cap the responses, which are the real killer**: DOM/a11y snapshots, console dumps, and network logs are huge — `MAX_MCP_OUTPUT_TOKENS=4000–8000` on small windows. Screenshots: set `--screenshotFormat=jpeg --screenshotQuality=60 --screenshotMaxWidth=1024` server-side; and note **screenshots are image blocks — only useful if the backend has vision**. Qwen3.8-27B does (vision encoder); Qwen3-8B does not — on text-only backends deny the screenshot tool and rely on `take_snapshot` (text a11y tree) instead.

Load it with `--strict-mcp-config --mcp-config devtools.json` so it's the *only* server, via plain MCP config rather than the plugin install (the plugin bundles skills, which re-adds skill-listing overhead).

**Budget math.** Trimmed harness (recipe-B level) + WebFetch + devtools `--slim` ≈ 4–6K tokens fixed — workable even at 32K, though a browsing session's *content* (pages, snapshots) fills a 32K window within a few tool calls regardless. Realistic floor for "web + browser control on Qwen": Qwen3-8B with YaRN at 131K, and comfortable on Qwen3.8-27B at 262K. Full 67-tool devtools + web content on native 32K does not meaningfully fit.

```jsonc
// devtools.json — pass via --mcp-config, with --strict-mcp-config
{
  "mcpServers": {
    "chrome-devtools": {
      "type": "stdio",
      "command": "npx",
      "args": ["-y", "chrome-devtools-mcp@latest", "--slim",
               "--screenshotFormat=jpeg", "--screenshotQuality=60", "--screenshotMaxWidth=1024"]
    }
  }
}
```

Recipe deltas: in recipes A/B drop `"WebFetch"` from the deny list (keep `"WebSearch"`), keep `MAX_MCP_OUTPUT_TOKENS` at 4000–8000, and confirm the haiku-slot mapping. Alternative worth benchmarking if even `--slim` is too heavy or the model fumbles the tools: no browser MCP at all — let the agent drive Playwright through Bash scripts (zero schema overhead, and script-writing is closer to what code-tuned Qwen models are good at).

## 11. Verification loop

1. Start a session, run `/context all` — record System prompt / System tools / MCP / Memory / Skills numbers.
2. Apply one lever, restart, re-run `/context`. (System prompt is rebuilt only on `/clear`/restart.)
3. On the server side, log request sizes (llama.cpp `--verbose`, vLLM metrics) — the ground truth in Qwen tokens, which is what actually fills the window.
4. Watch for the failure modes of over-stripping: model invents tool syntax (restore some tool guidance in your custom prompt), commits without conventions (add two lines to CLAUDE.md), background requests 400 (check beta-header leakage, §6).

---

## Sources

Official docs: code.claude.com/docs/en/{context-window, headless, cli-reference, env-vars, settings, permissions, mcp, skills, commands, model-config, costs, llm-gateway-protocol, agent-sdk/modifying-system-prompts}.

Measurements & community: jdhodges.com (`/context` numbers); aihero.dev "How To Kill The Bloat"; Piebald-AI/claude-code-system-prompts; getunblocked.com (GitHub MCP ~42K); mindstudio.ai (MCP overhead); zenn.dev/sqer (deny-rule savings); mykolaaleksandrov.dev (73% payload cut; llama.cpp prompt-cache fix); dev.to/mfolsom "The Ghost in the CLI"; roborhythms.com (local vLLM setup, KV-cache).

Chrome DevTools MCP: github.com/ChromeDevTools/chrome-devtools-mcp (67 tools, category flags, `--slim`, screenshot flags); claudemarketplaces.com (tool listing); mindstudio.ai (per-server ~18K upfront-schema measurement).

GitHub issues: anthropics/claude-code #52979 (~31K for "hi"), #46526, #30480/#66073 (tool removal), #30571 (`includeGitInstructions`), #57941 (skill budget vs 200K baseline), #20031/#22893/#30926 (beta-header leakage), #9636/#23751 (compact-threshold heuristics); ollama/ollama #15316 (no auto-compact on local windows); llama.cpp PR #17570 + discussion #27281 (Anthropic API; Qwen3.8 template fix); vllm-project/vllm #21313/#22627; anthropic-agent-sdk-typescript #115.

Qwen: huggingface.co/Qwen/{Qwen3-8B, Qwen3.8-27B, Qwen3-Next-80B-A3B-Instruct}; qwenlm.github.io (Qwen3-Coder blog; qwen-code docs); alibabacloud.com/help/en/model-studio/claude-code; ollama.com/blog/claude + docs.ollama.com/api/anthropic-compatibility; github.com/musistudio/claude-code-router; docs.litellm.ai/docs/tutorials/claude_non_anthropic_models (+ the 1.82.7/1.82.8 PyPI malware advisory); openrouter.ai listings (qwen3.5–3.8); yottalabs.ai, eesel.ai, marktechpost.com, venturebeat.com (Qwen3.5–3.8 generation reporting — secondary, treat specs as approximate).
