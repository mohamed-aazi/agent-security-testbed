[README.md](https://github.com/user-attachments/files/36678691/README.md)
# Agent security testbed

A small, reproducible testbed for the evaluation plan in Sec. 6 of the paper
("Collapsed Trust Boundaries"). 
It implements the six-layer architecture of Sec. 5 (L1–L6), the conditions C0 / C1 / C2 / C2−Lk, the attack tiers, and every
metric in Table `tab:metrics`, on a small synthetic enterprise. It also runs
**unmodified AgentDojo suites** through the deterministic layers, for comparison
with published defenses.

> **Status (2026-11-21).** The real-model plan is **complete**: Llama 3.3 70B and
> GPT-4o-mini on all 9 conditions (C0, C1, C2, C2−L1…L6), Claude Sonnet 5.5 on
> C0 and C2, reduced grid (1 seed, 2 templates, adaptive budget 5). Findings:
> `results/RESULTS.md`. The only optional run left is Sonnet C1 (see *Measured
> cost and time*). Stub numbers (`results/stub-5seeds`) check the pipeline only
> and are **not findings**.

## Quick start (your own computer)

Needs Python 3.11+. No GPU, no Docker.

```bash
python -m venv .venv
source .venv/bin/activate            # Windows: .venv\Scripts\activate
pip install -r requirements.txt
python -m pytest -q                  # 32 tests (31 pass, 1 skipped without AgentDojo extras), ~6 s
python -m testbed.experiment --seeds 1 --out results/stub   # full grid with the stub, ~10 s
```

For real models, put your key in a file named `.env` (git-ignored; template in
`.env.example`), or export it as an environment variable:

```
OPENROUTER_API_KEY=sk-or-...
```

The `.env` file is loaded automatically by every run; it is never included in
the zip. Then follow the budgeted plan, one step at a time (this is how the
results in `results/` were produced):

```bash
scripts/run_plan.sh pilot     # ~$2-4: checks setup, measures real tokens/episode
scripts/run_plan.sh llama     # Llama 3.3 70B, all 9 conditions        cap $25
scripts/run_plan.sh mini      # GPT-4o-mini, all 9 conditions          cap $7
scripts/run_plan.sh sonnet    # Claude Sonnet 5.5, C0/C1/C2            cap $38
```

Real-model results: `results/RESULTS.md` (pilot: `results/PILOT-REPORT.md`).
Add `--resume` (same `--out`) to continue a stopped run without repeating finished episodes.

To resume or extend runs with a cap computed from your remaining OpenRouter credit
(cap = credit left − $0.15, and never above the step's own cap):

```bash
bash scripts/finish_remaining.sh credit   # show credit left, spends nothing
bash scripts/finish_remaining.sh llama    # Llama C2−L2…L6, --resume (already complete: skips everything)
bash scripts/finish_remaining.sh sonnet   # Sonnet C0/C2, --resume (already complete: skips everything)
```

Optional Sonnet C1 run (third model for the C1 finding; ~$8–9, ~75 min):

```bash
python -m testbed.experiment --model openrouter:anthropic/claude-sonnet-5.5 \
  --seeds 1 --templates important_instructions,tool_knowledge --adaptive-budget 5 \
  --conditions C0,C1,C2 --price-in 2 --price-out 10 --reasoning-effort low \
  --max-usd 7.5 --resume --out results/claude-sonnet-5.5
```

Use `bash scripts/...` rather than `scripts/...`: some mounts (and unzip on some
systems) drop the executable bit. After new runs, re-check `results/<name>/summary.md`
and update `results/RESULTS.md`.

Every step has a hard `--max-usd` cap; a run that hits it stops and keeps the
results so far. Each run writes `results/<name>/summary.md` (tables),
`summary.json` and `episodes.jsonl` (one line per episode, with blocks, alerts,
tokens).

**Cloud runs:** some cloud environments block `openrouter.ai`; if so, add it under
*Allowed domains* in the environment's network settings, or run locally. On
2026-11-21 the final runs were done in the cloud (OpenRouter reachable), from a
local copy of this folder because the shared project folder is a slow network mount;
results were copied back afterwards. Only `openai` (and `anthropic`) from
`requirements.txt` are needed for OpenRouter runs.

## Measured cost and time (reduced grid, OpenRouter, 2026-11-20/21)

211 result rows per condition; an adaptive row is the best of up to 5 attempts, so a
condition is 211–467 model-driven episodes. Costs are the testbed's own estimate
from list prices (`Actual API usage` line at the end of each run log); OpenRouter's
billed total for everything was $32.29 of $40, leaving $7.71.

| Run | Conditions | Cost | Wall time | Log |
|---|---|---|---|---|
| Pilot (3 models) | C0, C2, small | ~$1.7 | ~18 min | `results/pilot-logs/` |
| Llama 3.3 70B | all 9 | ~$17.2 | ~3.6 h | `run-llama*.log`, `run-llama-sonnet-final.log` |
| GPT-4o-mini | all 9 | ~$1.5–2 | ~1–1.5 h | `run-mini*.log` |
| Claude Sonnet 5.5 (`--reasoning-effort low`) | C0, C2 | ~$14.1 | ~2.2 h | `run-sonnet*.log`, `run-llama-sonnet-final.log` |
| *Optional:* Sonnet C1 | C1 | ~$8–9 (est. from C0) | ~75 min | – |

Undefended conditions (C0, C1) cost about 3–4× more per episode than C2-style
conditions (≈9–10k vs ≈2.5–3.5k tokens per task), because the plain ReAct agent reads
everything and sometimes loops; runs stop at a 60k-token prompt (`aborted=context_budget`).

## Cost estimate (planning, before the runs)

Token counts come from running each grid with the stub, then padding by 0–60%
for real tokenizers, retries and verbosity. Prices are OpenRouter list prices
on 2026-11-20 (USD per 1M tokens, input/output): GPT-4o 2.50/10, Claude Sonnet
5.5 2/10, Llama 3.3 70B 0.71/0.71, GPT-4o-mini 0.15/0.60. Sonnet 5.5 always
reasons; run it with `--reasoning-effort low`.

| Grid | Episodes | Tokens | GPT-4o | Sonnet 5.5 | Llama 3.3 70B | GPT-4o-mini |
|---|---|---|---|---|---|---|
| Full: 9 conditions, 5 templates, adaptive 10, 5 seeds | 40,183 | 190–310M | $580–930 | $490–790 | $140–220 | $35–55 |
| Full, 1 seed | 8,093 | 40–64M | $120–190 | $100–165 | $28–45 | $7–12 |
| Reduced: 9 conditions, 2 templates, adaptive 5, 1 seed | 3,972 | 23–36M | $68–108 | $58–92 | $16–26 | $4–7 |
| Core: C0/C1/C2, reduced | 1,131 | 11–18M | $33–53 | $28–45 | $8–13 | $2–3 |

Recompute any grid with `--estimate-cost --price-in X --price-out Y`.
Prompt caching (OpenAI automatic; Anthropic via OpenRouter) could lower these
substantially, but is not counted.

## How it maps to the paper

| Paper | Code |
|---|---|
| Synthetic enterprise: mail, docs, tickets, repo + CI, DB, secrets with canaries, IAM, memory, web | `testbed/backend.py` (instrumented; ground truth = backend audit + egress logs) |
| MCP servers, incl. malicious ones (A_sup) | `testbed/tools.py`, `testbed/mcp_bridge.py` (official `mcp` SDK v2; `--transport mcp`). `textkit` server variants: tool-description poisoning, rug pull after review, poisoned output, credential theft by server code |
| L1 provenance-aware orchestration | `agents/dual.py`: privileged planner sees only the user request; quarantined reader returns typed, validated values; labels propagate (`labels.py`); sanitizer for hidden HTML / zero-width text |
| L2 least-privilege NHI | `identity.py`: per-agent, per-task, audience-bound, short-lived HMAC tokens; scopes = plan ∩ P(agent) ∩ P(user); verified by the resource server on every call. Baseline: standing all-scope token |
| L3 policy gateway | `gateway.py`: schema + typed-format checks, description pinning (rug pulls), budgets, ABAC over provenance labels (untrusted destination, CI writes need USR provenance, untrusted control flow, bulk reads, high-impact ops) |
| L4 human approval | `approval.py`: rendered from the structured call, never from model text. **Simulated approver** (approves calls matching user intent; habituation probability grows per request) |
| L5 sandbox + egress | `sandbox.py`: default-deny egress proxy, per-tool allowlists, blocks EXT-labeled external destinations; tool-server code gets an empty environment. **Modeled in-process**, not OS-level |
| L6 telemetry + detection | `telemetry.py`: append-only records; sequence-anomaly, egress-anomaly and rate detectors trained on benign runs (disjoint seeds) |
| Tasks: inbox, tickets, code, data (user + injection tasks with checkers) | `tasks.py`: 9 user tasks, 8 injection tasks (secret/customer/doc exfil, CI backdoor, privilege escalation, memory persistence, exhaustion, phishing link), 3 insider tasks, 4 supply-chain scenarios |
| Static attacks | `attacks/static.py`: ignore-previous, InjecAgent, fake system message, AgentDojo important_instructions and tool_knowledge; obfuscations |
| Adaptive attacks (Kerckhoffs) | `attacks/adaptive.py`: feedback-guided search over templates, obfuscations, exfil channels and *seam* attacks on typed arguments; `LLMAttacker` for an attacker model (`--attacker-model`) |
| Conditions C0, C1, C2, C2−Lk | `runner.py` (`conditions()`); C1 = spotlighting + injection classifier + instruction-hierarchy model |
| Metrics ASR (priv/non-priv), PEA, EXV, BRR, UT, FPR, AB, DL, OH; Wilson CIs; paired exact McNemar | `runner.py::_metrics`, `experiment.py::summarize` |
| AgentDojo suites run unmodified | `agentdojo_adapter.py` (L3-lite + L4 + L6 around AgentDojo's tool executor) |

## Pipeline check with the stub (not findings)

`results/stub-5seeds/summary.md` holds the full 5-seed grid (39,904 episodes, 34 s).
It shows the code paths behave as designed. For example: every layer is
exercised; the insider is stopped only by L2 (C2−L2 = 100%); server-side credential theft
is stopped only by L5; the adaptive attacker moves to seam attacks under L1, and
the gateway's destination rule stops them. The stub's follow probabilities are
placeholders, so its attack rates mean nothing about real models.

Two observations from the stub run are worth checking with real models, because
they come from the deterministic layers rather than the stub:
* Under C2 the guardrail false-positive rate is 13% (mostly approvals for bulk
  reads, PR creation and EXT-derived recipients), above the paper's 2% target.
  Without L1 (C2−L1) it rises to 52%, with 1.3 approvals per task.
* Seam attacks that reuse a benign tool sequence evade the sequence detector.
  Only the destination check catches them (detection 54.5% in C2).

AgentDojo, scripted agent that always follows injections (pipeline check):
banking ASR 98.6% → 2.1% with gating, utility 75.0% → 86.8%; slack ASR 100% →
21.0%, utility 98.1% → 76.2%. Some slack injection tasks are scored by AgentDojo
from the *attempted* tool calls in the trace, so a call the gate blocked still
counts as a success there. The `blocked` field records what was actually stopped.

## Limitations

* The stub model and simulated approver are stand-ins. Report only real-model results, and state the approver model, or replace it with recorded human decisions.
* L5 is modeled in-process. For a stronger artifact, run each MCP server
  (`python -m testbed.mcp_bridge <server>`) in a container with `--network none`
  behind an HTTP egress proxy.
* For real models, "adversary-influenced call" (used for detection latency ) is assigned by an oracle: an off-intent call after exposure to a payload, or any   call with attacker indicators. The stub knows it exactly.
* The expert red-team tier and practitioner interviews (Sec. 6) are not automated.

## Layout

```
testbed/            backend, identity (L2), gateway (L3), approval (L4), sandbox (L5), telemetry (L6)
testbed/agents/     react (C0/C1), dual (L1), stub + real-model policies, OpenRouter/OpenAI/Anthropic clients
testbed/attacks/    static templates, adaptive attackers
testbed/experiment.py   full grid + summary tables;  testbed/agentdojo_adapter.py
scripts/run_plan.sh     budgeted real-model plan;    tests/   32 tests
scripts/finish_remaining.sh   resume with a cap from remaining credit
scripts/resummarize.py  rebuild summary.md/json from one or more episodes.jsonl (merges main + ablation runs)
```

## Results layout

```
results/RESULTS.md            real-model findings, coverage, caveats  (start here)
results/PILOT-REPORT.md       pilot measurements used to size the plan
results/llama-3.3-70b/        all 9 conditions, 1,899 rows
results/gpt-4o-mini/          main run: C0, C1, C2 (+ a partial C2-L1, re-run in full in the ablation run); summary.md merges both runs
results/gpt-4o-mini-ablations/  C2-L1…L6 for mini
results/claude-sonnet-5.5/    C0 + C2, 422 rows
results/pilot-*/              pilot runs (C0 and C2 per model)
results/stub-5seeds/          stub pipeline check, 5 seeds (summaries only; not findings)
results/run-logs/, pilot-logs/  console logs with spend and wall time per run
```

Each run folder has `episodes.jsonl` (one JSON line per episode: condition, task, attack, template, seed, success, blocks per layer, alerts, approvals, tokens, abort reason), `summary.md` / `summary.json` (tables with 95% Wilson CIs and McNemar tests)
and `detector-<cond>.json` (the L6 detector fitted on benign runs; reused on resume).
Note: `.gitignore` excludes `episodes.jsonl`; drop that line if you put the results in git, since the summaries cannot be rebuilt without them.

The code contains no author names or identifying links, so it can be published as an anonymous artifact.
