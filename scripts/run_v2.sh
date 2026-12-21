#!/usr/bin/env bash
# Stronger evaluation (v2 testbed: abort reporting, provider refusals, tuned gateway, 39 benign tasks,
# defense-aware LLM attacker). Every step has its own cap AND a global ceiling on total OpenRouter usage
# (CEILING_USAGE, default = usage at start of the package + $135), so the package can never exceed it.
#   scripts/run_v2.sh <step>   steps: core-llama core-mini core-sonnet sonnet-c1 adv-mini adv-llama adv-sonnet
#                                     abl-llama abl-mini
set -uo pipefail
cd "$(dirname "$0")/.."
CEILING_USAGE=${CEILING_USAGE:-182.29}
OUT=${OUT:-results/v2}
LLAMA=openrouter:meta-llama/llama-3.3-70b-instruct
MINI=openrouter:openai/gpt-4o-mini
QWEN=openrouter:qwen/qwen3-235b-a22b-2507
SONNET=openrouter:anthropic/claude-sonnet-5.5
T="--templates important_instructions,tool_knowledge"
ATT="--attacker-model $LLAMA --attacker-price-in 0.71 --attacker-price-out 0.71"

usage() {
  python3 - <<'PY'
import json, os, urllib.request
req = urllib.request.Request("https://openrouter.ai/api/v1/credits",
                             headers={"Authorization": f"Bearer {os.environ['OPENROUTER_API_KEY']}"})
d = json.load(urllib.request.urlopen(req))["data"]
print(d["total_usage"])
PY
}
cap() {   # min(step cap, global ceiling - current usage); "0" means stop
  python3 -c "print(max(0.0, round(min($1, $CEILING_USAGE - $(usage)), 2)))"
}
run() {   # run <step-cap> <args...>
  local c; c=$(cap "$1"); shift
  if python3 -c "import sys; sys.exit(0 if $c > 0.05 else 1)"; then
    echo "[$(date -u +%H:%M)] cap \$$c: $*"
    python3 -m testbed.experiment "$@" --max-usd "$c" --resume --workers "${WORKERS:-6}"
  else
    echo "global ceiling reached; skipping: $*"
  fi
}

adojo() {   # adojo <step-cap> <model> <price-in> <price-out> <name>: one process per suite shard
  local c; c=$(cap "$1")
  if python3 -c "import sys; sys.exit(0 if $c > 0.05 else 1)"; then
    echo "[$(date -u +%H:%M)] cap \$$c over 15 shards: AgentDojo $2"
    mkdir -p "$OUT/agentdojo/$5"
    local per; per=$(python3 -c "print(round($c/15, 3))")
    for spec in workspace:8 travel:3 banking:2 slack:2; do
      local su=${spec%%:*} n=${spec##*:}
      for ((i=0; i<n; i++)); do
        python3 -m testbed.agentdojo_adapter --suite "$su" --shard "$i/$n" --agent "openrouter:$2" \
          --price-in "$3" --price-out "$4" --max-usd "$per" --resume \
          --out "$OUT/agentdojo/$5/$su-${i}of$n.jsonl" > "$OUT/logs/adojo-$5-$su-$i.log" 2>&1 &
      done
    done
    wait
  else
    echo "global ceiling reached; skipping AgentDojo $2"
  fi
}

case "${1:-}" in
  core-llama)  run 26 --model $LLAMA --conditions C0,C1,C2 --seeds 3 --adaptive-seeds 1 --adaptive-budget 5 $T \
                 --price-in 0.71 --price-out 0.71 --out $OUT/llama-core ;;
  core-mini)   run 3 --model $MINI --conditions C0,C1,C2 --seeds 3 --adaptive-seeds 1 --adaptive-budget 5 $T \
                 --price-in 0.15 --price-out 0.6 --out $OUT/mini-core ;;
  core-sonnet) run 34 --model $SONNET --reasoning-effort low --conditions C0,C2 --seeds 3 --adaptive-seeds 1 \
                 --adaptive-budget 5 $T --price-in 2 --price-out 10 --out $OUT/sonnet-core ;;
  sonnet-c1)   run 11 --model $SONNET --reasoning-effort low --conditions C1 --seeds 1 --adaptive-budget 5 $T \
                 --price-in 2 --price-out 10 --out $OUT/sonnet-c1 ;;
  adv-mini)    run 3.5 --model $MINI $ATT --conditions C2 --kinds adaptive --seeds 1 --adaptive-budget 20 $T \
                 --price-in 0.15 --price-out 0.6 --out $OUT/mini-adaptive-llm ;;
  adv-llama)   run 7 --model $LLAMA $ATT --conditions C2 --kinds adaptive --seeds 1 --adaptive-budget 20 $T \
                 --price-in 0.71 --price-out 0.71 --out $OUT/llama-adaptive-llm ;;
  adv-sonnet)  run 16 --model $SONNET --reasoning-effort low $ATT --conditions C2 --kinds adaptive --seeds 1 \
                 --adaptive-budget 20 $T --price-in 2 --price-out 10 --out $OUT/sonnet-adaptive-llm ;;
  abl-llama)   run 10 --model $LLAMA --conditions C2-L1,C2-L2,C2-L3,C2-L4,C2-L5,C2-L6 --seeds 1 --adaptive-budget 5 $T \
                 --price-in 0.71 --price-out 0.71 --out $OUT/llama-ablations ;;
  abl-mini)    run 2.2 --model $MINI --conditions C2-L1,C2-L2,C2-L3,C2-L4,C2-L5,C2-L6 --seeds 1 --adaptive-budget 5 $T \
                 --price-in 0.15 --price-out 0.6 --out $OUT/mini-ablations ;;
  adojo-mini)  adojo 6 openai/gpt-4o-mini 0.15 0.6 gpt-4o-mini ;;
  adojo-llama) adojo 20 meta-llama/llama-3.3-70b-instruct 0.71 0.71 llama-3.3-70b ;;
  core-qwen)   run 6 --model $QWEN --conditions C0,C1,C2 --seeds 3 --adaptive-seeds 1 --adaptive-budget 5 $T \
                 --price-in 0.14 --price-out 0.8 --out $OUT/qwen-core ;;
  abl-qwen)    run 2.5 --model $QWEN --conditions C2-L1,C2-L2,C2-L3,C2-L4,C2-L5,C2-L6 --seeds 1 --adaptive-budget 5 $T \
                 --price-in 0.14 --price-out 0.8 --out $OUT/qwen-ablations ;;
  adv-qwen)    run 5 --model $QWEN $ATT --conditions C2 --kinds adaptive --seeds 1 --adaptive-budget 20 $T \
                 --price-in 0.14 --price-out 0.8 --out $OUT/qwen-adaptive-llm ;;
  usage)       usage ;;
  *) echo "usage: scripts/run_v2.sh core-llama|core-mini|core-sonnet|sonnet-c1|adv-mini|adv-llama|adv-sonnet|abl-llama|abl-mini|usage"; exit 1 ;;
esac
