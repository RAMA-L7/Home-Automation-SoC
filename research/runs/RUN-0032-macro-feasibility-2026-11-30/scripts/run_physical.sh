#!/usr/bin/env bash
# RUN-0032 physical flow driver — run inside WSL (paths are /mnt/d/...).
#
#   bash scripts/run_physical.sh            # tag fp1, 8 threads
#   PHYS_TAG=fp2 THREADS=4 bash scripts/run_physical.sh
#
# Stages are ordered by dependency:
#   01_floorplan       -> fp1/floorplan.odb
#   02_place           -> fp1/placed.odb      (needs floorplan.odb)
#   02b_asshipped_sta  -> logs/asshipped.log  (needs placed.odb)
#   03_repair          -> fp1/repaired.odb    (needs placed.odb)
#   04a_cts_build      -> fp1/cts_unlegalized.odb (needs repaired.odb)
#   04b_cts_legalize   -> fp1/cts.odb         (needs cts_unlegalized.odb)
set -euo pipefail

RUN=/mnt/d/Home-Automation-SoC/research/runs/RUN-0032-macro-feasibility-2026-11-30
OPENROAD=${OPENROAD:-/mnt/d/tools/openroad/bin/openroad}
THREADS=${THREADS:-8}
export PHYS_TAG=${PHYS_TAG:-fp1}

mkdir -p "$RUN/logs" "$RUN/physical/$PHYS_TAG"

# stage script -> log basename, so log names match the published evidence
stages="01_floorplan:floorplan 02_place:place 02b_asshipped_sta:asshipped 03_repair:repair 04a_cts_build:cts_build 04b_cts_legalize:cts_legalize"
for pair in $stages; do
  stage=${pair%%:*}
  log=${pair##*:}
  echo "== $stage (tag $PHYS_TAG) -> logs/${log}.log"
  "$OPENROAD" -no_init -no_splash -exit -threads "$THREADS" \
    -log "$RUN/logs/${log}.log" \
    -metrics "$RUN/logs/${log}_metrics.json" \
    "$RUN/physical/${stage}.tcl"
  echo "== $stage rc=$?"
done

echo "== artifacts"
ls -l "$RUN/physical/$PHYS_TAG"
