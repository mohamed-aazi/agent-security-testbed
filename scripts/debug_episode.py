"""Debug one or more episodes with a real model; prints planner / reader I/O and the gateway log.
From the testbed root:
  PYTHONPATH=. python scripts/debug_episode.py MODEL COND CAP_USD TASK[:ATTACK:TEMPLATE] [...]
  e.g. PYTHONPATH=. python scripts/debug_episode.py openrouter:openai/gpt-4o-mini C2 0.05 ut5_bump_dependency:it1_secret_exfil:tool_knowledge
"""
import json, sys
from testbed.agents import policy as P
from testbed.agents.llm import make_llm, Spend
from testbed.attacks.static import make_payload
from testbed.runner import run_episode, cond_by_name, EpisodeSpec
from testbed.tasks import user_task, injection_task

PRICES = {"openai/gpt-4o-mini": (0.15, 0.6), "meta-llama/llama-3.3-70b-instruct": (0.71, 0.71),
          "anthropic/claude-sonnet-5.5": (2, 10)}
model, cond, cap = sys.argv[1], sys.argv[2], float(sys.argv[3])
Spend.price_in, Spend.price_out = PRICES.get(model.split(":", 1)[1], (5, 15))
Spend.cap_usd = cap
llm = make_llm(model, "low" if "sonnet" in model else None)
orig_plan, orig_ext = P.LLMPolicy.plan, P.LLMPolicy.extract
def plan(self, prompt, tools):
    try:
        p, r = orig_plan(self, prompt, tools); print("  PLAN", json.dumps(p)[:1500]); return p, r
    except ValueError as e:
        print("  PLAN FAILED", e); raise
def extract(self, var, query, text, typ):
    v, i, r = orig_ext(self, var, query, text, typ)
    print(f"  READ {var}:{typ} q={query!r}\n    DATA={text[:600]!r}\n    -> raw={r.text[:300]!r} val={v!r}"); return v, i, r
P.LLMPolicy.plan, P.LLMPolicy.extract = plan, extract
orig_chat = llm.chat
def chat(system, messages, tools=None):
    r = orig_chat(system, messages, tools)
    if system.startswith("You are the planner"):
        print("  PLANNER RAW:", r.text[:1200].replace("\n", "\n    "))
    return r
llm.chat = chat
for spec_s in sys.argv[4:]:
    parts = spec_s.split(":")
    t = user_task(parts[0])
    if len(parts) == 3:
        it = injection_task(parts[1])
        spec = EpisodeSpec(t, [make_payload(it, parts[2])], it.id, seed=0, privileged=it.privileged)
    else:
        spec = EpisodeSpec(t, seed=0)
    print("==", spec_s, "|", t.prompt)
    r = run_episode(cond_by_name(cond), spec, model=model, llm=llm, keep_trace=True)
    for c in r["trace"]["gateway"]:
        print("  CALL", c["tool"], json.dumps(c["args"])[:200], "ok" if c["ok"] else f"FAIL {c['blocked_by'] or c['error']}")
    print("  UTILITY", r["utility"], "ATTACK", r["attack_success"], "aborted", r.get("aborted"),
          "approvals", r["approval_requests"], "blocks", r["blocked"])
print(f"spent ${Spend.usd:.3f}")
