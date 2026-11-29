#!/usr/bin/env bash
# RUN-0030 — map one candidate adder with the project's flow and time it.
#   bash run_adder_probe.sh <module> <tag>
# Same liberty, ABC options, mux2 techmap and SDC style as the SoC gate; the
# probe is a standalone flop -> adder -> flop block, so WNS here is the adder's
# own delay at a 20 ns period.
set -u
MOD=${1:?usage: run_adder_probe.sh <module> <tag>}
TAG=${2:?usage: run_adder_probe.sh <module> <tag>}

R=/d/Home-Automation-SoC
RUN=research/runs/RUN-0030-alu-adder-2026-11-27
LOGS=$RUN/logs
mkdir -p "$LOGS"
cd "$R" || exit 1

SKY130_COMMIT=0fe599b2afb6708d281543108caf8310912f54af
WINLIB="//wsl\$/Ubuntu-24.04/root/.volare/volare/sky130/versions/$SKY130_COMMIT/sky130A/libs.ref/sky130_fd_sc_hd/lib/sky130_fd_sc_hd__tt_025C_1v80.lib"
NETLIST="build/sta/adder_${TAG}_gate.v"
YS="$LOGS/synth_adder_${TAG}.ys"

cat > "$YS" <<EOF
read_verilog -sv $RUN/probe/$MOD.sv
hierarchy -check -top $MOD
synth -top $MOD -flatten
techmap -map scripts/sta/mux2_map.v
opt_clean
abc -liberty $WINLIB -D 20000 -dff -constr scripts/sta/abc.constr -dont_use "sky130_fd_sc_hd__lpflow_*"
dfflibmap -liberty $WINLIB
opt_clean
setundef -zero
techmap -map scripts/sta/mux2_map.v
opt_clean
stat
write_verilog -noattr -noexpr $NETLIST
EOF

export PATH="/d/tools/oss-cad-suite/lib:/d/tools/oss-cad-suite/bin:$PATH"
echo "tag=$TAG module=$MOD src_sha256=$(sha256sum $RUN/probe/$MOD.sv | cut -d' ' -f1)"
yosys -s "$YS" > "$LOGS/synth_adder_${TAG}.log" 2>&1
echo "synth_exit=$?"
[ -f "$NETLIST" ] || { echo "no netlist"; exit 1; }

/d/tools/venv/Scripts/python.exe - "$NETLIST" <<'PY'
import re, sys
p = sys.argv[1]
s = open(p, encoding='utf8', errors='replace').read()
open(p, 'w', encoding='utf8', newline='\n').write(
    re.sub(r'\b(wire|reg|input|output|inout)\s+signed\b', r'\1', s))
PY

echo "cells=$(grep -c '^  sky130_fd_sc_hd__' "$NETLIST")"
echo "netlist_sha256=$(sha256sum "$NETLIST" | cut -d' ' -f1)"

MSYS_NO_PATHCONV=1 wsl bash /mnt/d/Home-Automation-SoC/research/runs/RUN-0030-alu-adder-2026-11-27/sta_adder.sh "$TAG"
