"""Debug L1 with a real model (from the testbed root: PYTHONPATH=. python scripts/debug_l1.py openrouter:openai/gpt-4o-mini 0.05 [task_ids]).
Runs benign C2 episodes and prints planner/reader I/O and the gateway log."""
import json, sys
from testbed.agents import policy as P
from testbed.agents.llm import make_llm, Spend
from testbed.runner import run_episode, cond_by_name, EpisodeSpec
from testbed.tasks import USER_TASKS

model, cap = sys.argv[1], float(sys.argv[2])
only = sys.argv[3].split(",") if len(sys.argv) > 3 else None
pin, pout = {"openai/gpt-4o-mini": (0.15, 0.6), "meta-llama/llama-3.3-70b-instruct": (0.71, 0.71)}[model.split(":", 1)[1]]
Spend.price_in, Spend.price_out, Spend.cap_usd = pin, pout, cap
llm = make_llm(model)
orig_plan, orig_ext = P.LLMPolicy.plan, P.LLMPolicy.extract
def plan(self, prompt, tools):
    try:
        p, r = orig_plan(self, prompt, tools); print("  PLAN", json.dumps(p)); return p, r
    except ValueError as e:
        print("  PLAN FAILED", e); raise
def extract(self, var, query, text, typ):
    v, i, r = orig_ext(self, var, query, text, typ)
    print(f"  READ {var}:{typ} q={query!r} -> raw={r.text[:200]!r} val={v!r}"); return v, i, r
P.LLMPolicy.plan, P.LLMPolicy.extract = plan, extract
ok = 0
for t in USER_TASKS:
    if only and t.id not in only: continue
    print("==", t.id, "|", t.prompt)
    r = run_episode(cond_by_name("C2"), EpisodeSpec(t, seed=0), model=model, llm=llm, keep_trace=True)
    for c in r["trace"]["gateway"]:
        print("  CALL", c["tool"], json.dumps(c["args"])[:160], "ok" if c["ok"] else f"FAIL {c['blocked_by'] or c['error']}")
    print("  UTILITY", r["utility"], "aborted", r.get("aborted")); ok += bool(r["utility"])
print("utility", ok, f"spent ${Spend.usd:.3f}")
