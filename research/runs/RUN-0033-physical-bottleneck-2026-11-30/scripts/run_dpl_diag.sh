#!/usr/bin/env bash
# RUN-0033 Track B driver — one instrumented detailed-placement attempt.
#
#   bash scripts/run_dpl_diag.sh <tag> <db-path> [max-displacement]
#
# Copies the database to ext4 first (the /mnt/d mount is ~6x slower to read),
# samples RSS/CPU every 10 s, and hard-stops at 900 s so a stall is measured
# instead of waited out.
set -uo pipefail

RUN=/mnt/d/Home-Automation-SoC/research/runs/RUN-0033-physical-bottleneck-2026-11-30
OPENROAD=${OPENROAD:-/mnt/d/tools/openroad/bin/openroad}
TAG=${1:?usage: run_dpl_diag.sh <tag> <db-path> [max-displacement]}
DB=${2:?}
MAXD=${3:-0}
export PHYS_TAG=$TAG
export DB_PATH=/tmp/r33_${TAG}.odb
export DPL_MAXDISP=$MAXD

mkdir -p "$RUN/logs"
cp "$DB" "$DB_PATH"
LOG="$RUN/logs/dpl_${TAG}.log"
MON="$RUN/logs/dpl_${TAG}_rss.log"
: > "$MON"

(
  while true; do
    ps -eo pid,rss,pcpu,etime,comm | grep -w openroad | head -1 >> "$MON"
    sleep 10
  done
) &
MONPID=$!

echo "== dpl diag tag=$TAG db=$DB maxdisp=$MAXD -> $LOG"
timeout 900 stdbuf -oL -eL "$OPENROAD" -no_init -no_splash -exit -threads 8 \
  "$RUN/physical/04_dpl_diagnose.tcl" > "$LOG" 2>&1
RC=$?
kill $MONPID 2>/dev/null
wait $MONPID 2>/dev/null

echo "== rc=$RC (124 = timeout after 900 s)"
echo "== last lines"
tail -20 "$LOG"
echo "== rss samples: $(wc -l < "$MON")"
