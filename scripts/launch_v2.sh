#!/usr/bin/env bash
# (Re)start every v2 chain; each step resumes from its saved rows. Safe to run again after a restart.
cd "$(dirname "$0")/.."
L=results/v2/logs; mkdir -p $L
chain() { local name=$1; shift
  pgrep -f "launch-chain-$name" >/dev/null && { echo "$name already running"; return; }
  nohup setsid bash -c "exec -a launch-chain-$name bash -c 'for s in $*; do scripts/run_v2.sh \$s >> $L/\$s.log 2>&1; echo \"\$(date -u +%H:%M) \$s EXIT \$?\" >> $L/chain-$name.log; done'" >/dev/null 2>&1 &
}
chain llama core-llama abl-llama adv-llama
chain mini core-mini abl-mini adv-mini
chain sonnet core-sonnet sonnet-c1 adv-sonnet
chain qwen core-qwen abl-qwen adv-qwen
chain adojo-mini adojo-mini
chain adojo-llama2 adojo-llama
