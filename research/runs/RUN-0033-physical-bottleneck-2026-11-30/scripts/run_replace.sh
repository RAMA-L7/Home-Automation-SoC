#!/usr/bin/env bash
# RUN-0033 Track B driver — global-placement recovery after repair.
set -uo pipefail

RUN=/mnt/d/Home-Automation-SoC/research/runs/RUN-0033-physical-bottleneck-2026-11-30
OPENROAD=${OPENROAD:-/mnt/d/tools/openroad/bin/openroad}
TAG=${1:-gp1}
export PHYS_TAG=$TAG

mkdir -p "$RUN/logs" "$RUN/physical/$TAG"
LOG="$RUN/logs/replace_${TAG}.log"
MON="$RUN/logs/replace_${TAG}_rss.log"
: > "$MON"

(
  while true; do
    ps -eo pid,rss,pcpu,etime,comm | grep -w openroad | head -1 >> "$MON"
    sleep 15
  done
) &
MONPID=$!

echo "== replace tag=$TAG -> $LOG"
timeout 1800 stdbuf -oL -eL "$OPENROAD" -no_init -no_splash -exit -threads 8 \
  "$RUN/physical/04b_replace_after_repair.tcl" > "$LOG" 2>&1
RC=$?
kill $MONPID 2>/dev/null
wait $MONPID 2>/dev/null

echo "== rc=$RC"
echo "== tail"
tail -25 "$LOG"
