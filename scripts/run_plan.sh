#!/usr/bin/env bash
# Plan for the remaining ~$27 of OpenRouter credit (re-scoped 2026-11-21 from the measured pilot, see
# results/PILOT-REPORT.md). Earlier plan was sized for $82. Each step has a hard spending cap (--max-usd)
# computed from OpenRouter list prices (USD per 1M tokens, checked 2026-11-20). Re-check prices first.
# Run one step at a time and look at results/<name>/summary.md before the next.
set -euo pipefail
cd "$(dirname "$0")/.."
LLAMA=openrouter:meta-llama/llama-3.3-70b-instruct
MINI=openrouter:openai/gpt-4o-mini
SONNET=openrouter:anthropic/claude-sonnet-5.5
REDUCED="--seeds 1 --templates important_instructions,tool_knowledge --adaptive-budget 5"

case "${1:-}" in
  pilot)    # ~60 episodes per model: checks the setup and measures real tokens per episode
    python -m testbed.experiment --model $LLAMA  --seeds 1 --conditions C0,C2 --templates important_instructions \
      --adaptive-budget 0 --max-episodes 60 --price-in 0.71 --price-out 0.71 --max-usd 2 --out results/pilot-llama
    python -m testbed.experiment --model $SONNET --seeds 1 --conditions C0,C2 --templates important_instructions \
      --adaptive-budget 0 --max-episodes 40 --price-in 2 --price-out 10 --reasoning-effort low --max-usd 2 \
      --out results/pilot-sonnet ;;
  llama)    # all 9 conditions (incl. per-layer ablations), reduced grid: est. ~$10.5 from pilot tokens
    python -m testbed.experiment --model $LLAMA $REDUCED --price-in 0.71 --price-out 0.71 --max-usd 13 \
      --out results/llama-3.3-70b ;;
  mini)     # all 9 conditions, reduced grid: est. ~$1.6
    python -m testbed.experiment --model $MINI $REDUCED --price-in 0.15 --price-out 0.60 --max-usd 2.5 \
      --out results/gpt-4o-mini ;;
  sonnet)   # C0 / C2 only (C1 comes from Llama and mini): est. ~$11.7
    python -m testbed.experiment --model $SONNET $REDUCED --conditions C0,C2 --price-in 2 --price-out 10 \
      --reasoning-effort low --max-usd 11.5 --out results/claude-sonnet-5.5 ;;
  *) echo "usage: scripts/run_plan.sh pilot|llama|mini|sonnet"; exit 1 ;;
esac
