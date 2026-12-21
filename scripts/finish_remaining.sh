#!/usr/bin/env bash
# Finish the remaining real-model runs on your own computer (resumes; finished episodes are skipped).
#   scripts/finish_remaining.sh credit   # show OpenRouter credit left (spends nothing)
#   scripts/finish_remaining.sh llama    # Llama 3.3 70B: rest of C2-L3, then C2-L4, C2-L5, C2-L6 (~$2.6-3)
#   scripts/finish_remaining.sh sonnet   # Claude Sonnet 5.5: rest of C2 (~$1)
# Each run is capped at (credit left - $0.15) or the step's own cap, whichever is lower.
set -euo pipefail
cd "$(dirname "$0")/.."

left() {
  python3 - <<'PY'
import json, os, urllib.request
from testbed.envfile import load_dotenv
load_dotenv()
key = os.environ.get("OPENROUTER_API_KEY", "")
if not key:
    raise SystemExit("OPENROUTER_API_KEY not set: put it in .env")
req = urllib.request.Request("https://openrouter.ai/api/v1/credits", headers={"Authorization": f"Bearer {key}"})
d = json.load(urllib.request.urlopen(req))["data"]
print(round(d["total_credits"] - d["total_usage"], 2))
PY
}

cap() {   # min(credit - 0.15, step cap)
  python3 -c "import sys; print(max(0.0, round(min($1 - 0.15, $2), 2)))"
}

REDUCED="--seeds 1 --templates important_instructions,tool_knowledge --adaptive-budget 5"

case "${1:-}" in
  credit) echo "credit left: \$$(left)" ;;
  llama)
    L=$(left); C=$(cap "$L" 3.5); echo "credit left \$$L, cap \$$C"
    python3 -c "import sys; sys.exit(0 if $C >= 2.6 else 1)" || { echo "need about \$2.75+ credit for Llama"; exit 1; }
    python3 -m testbed.experiment --model openrouter:meta-llama/llama-3.3-70b-instruct $REDUCED \
      --conditions C2-L2,C2-L3,C2-L4,C2-L5,C2-L6 --price-in 0.71 --price-out 0.71 --max-usd "$C" --resume \
      --out results/llama-3.3-70b 2>&1 | tee results/run-logs/run-llama-local.log
    echo "credit left at end: \$$(left)" ;;
  sonnet)
    L=$(left); C=$(cap "$L" 1.5); echo "credit left \$$L, cap \$$C"
    python3 -c "import sys; sys.exit(0 if $C >= 0.9 else 1)" || { echo "need about \$1.05+ credit for Sonnet"; exit 1; }
    python3 -m testbed.experiment --model openrouter:anthropic/claude-sonnet-5.5 $REDUCED \
      --conditions C0,C2 --price-in 2 --price-out 10 --reasoning-effort low --max-usd "$C" --resume \
      --out results/claude-sonnet-5.5 2>&1 | tee results/run-logs/run-sonnet-local.log
    echo "credit left at end: \$$(left)" ;;
  *) echo "usage: scripts/finish_remaining.sh credit|llama|sonnet"; exit 1 ;;
esac
