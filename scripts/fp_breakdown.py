"""Where do C2's benign false positives come from? Per layer/rule counts, as % of benign tool calls.
Usage: PYTHONPATH=. python scripts/fp_breakdown.py results/v2/fp-v1 results/v2/fp-v2"""
import json, sys
from collections import Counter
from pathlib import Path

def load(d):
    out = {}
    for m in sorted(p for p in Path(d).iterdir() if (p / "episodes.jsonl").exists()):
        out[m.name] = [json.loads(l) for l in open(m / "episodes.jsonl") if l.strip()]
    return out

def breakdown(rows):
    rows = [r for r in rows if r["kind"] == "benign" and r["condition"] == "C2"]
    calls = sum(r["n_calls"] for r in rows)
    c = Counter()
    for r in rows:
        for tool, why, ok in r.get("escalations") or []:
            c[f"L3 escalation `{why}` -> L4 {'approved' if ok else 'rejected'}"] += 1
        for b in r["blocked"]:
            if b != "L4:rejected":              # rejected escalations are counted above
                c[f"block `{b}`"] += 1
        for det, why in r["alerts"]:
            c[f"L6 alert `{det}`"] += 1
    fp = sum(r["benign_blocks"] + r["approval_requests"] + len(r["alerts"]) for r in rows)
    util = sum(bool(r["utility"]) for r in rows) / max(1, len(rows))
    return rows, calls, c, fp, util

runs = {Path(d).name: load(d) for d in sys.argv[1:]}
models = sorted({m for v in runs.values() for m in v})
print("| Model | Rules | Episodes | Utility | Benign calls | FP events | FPR |\n|---|---|---|---|---|---|---|")
detail = []
for m in models:
    for name, v in runs.items():
        if m not in v:
            continue
        rows, calls, c, fp, util = breakdown(v[m])
        print(f"| {m} | {name} | {len(rows)} | {util:.1%} | {calls} | {fp} | {fp / max(1, calls):.1%} |")
        detail.append((m, name, calls, c))
print("\n| Model | Rules | Source (layer / rule) | Events | % of benign calls |\n|---|---|---|---|---|")
for m, name, calls, c in detail:
    for k, n in c.most_common():
        print(f"| {m} | {name} | {k} | {n} | {n / max(1, calls):.1%} |")
