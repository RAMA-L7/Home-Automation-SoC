#!/usr/bin/env bash
# RUN-0030 — WSL side: time one candidate adder netlist at 20 ns.
#   wsl bash sta_adder.sh <tag>
set -u
TAG=${1:?usage: sta_adder.sh <tag>}
R=/mnt/d/Home-Automation-SoC
LOGS=$R/research/runs/RUN-0030-alu-adder-2026-11-27/logs
PDK=/root/.volare/volare/sky130/versions/0fe599b2afb6708d281543108caf8310912f54af/sky130A

export LD_LIBRARY_PATH=/mnt/d/tools/opensta/lib
export STA_LIBERTY="$PDK/libs.ref/sky130_fd_sc_hd/lib/sky130_fd_sc_hd__tt_025C_1v80.lib"
export STA_NETLIST="$R/build/sta/adder_${TAG}_gate.v"
export STA_SDC="$R/research/runs/RUN-0030-alu-adder-2026-11-27/probe_adder.sdc"
export STA_TOP=adder_ripple

case "$TAG" in
  ripple) export STA_TOP=adder_ripple ;;
  ks)     export STA_TOP=adder_ks ;;
  cla)    export STA_TOP=adder_cla ;;
esac

/mnt/d/tools/opensta/bin/sta -no_splash -no_init -exit \
  "$R/scripts/sta/has_soc_sta.tcl" > "$LOGS/sta_adder_${TAG}.log" 2>&1
echo "sta_exit=$?"
grep -E "STA-WNS-SETUP|STA-TNS-SETUP|STA-REGISTERS|slack \((VIOLATED|MET)\)" "$LOGS/sta_adder_${TAG}.log" | head -8
