#!/usr/bin/env bash
# RUN-0036 — map one core variant with the project's exact synthesis template and
# run the project's exact STA, so the comparison is like-for-like.
#
#   bash run_synth_sta.sh <core.sv> <tag>
#
# Byte-identical synthesis inputs to `node scripts/eda/run_sta.js` and to
# RUN-0030: rtl/filelist.f order, scripts/sta/synth_has_soc.ys, the same
# liberty, the same ABC line, the same `wire signed` strip, the same SDC.
# The variant core only ever exists under this run directory; tracked RTL is
# never modified.
set -u

CORE=${1:?usage: run_synth_sta.sh <core.sv> <tag>}
TAG=${2:?usage: run_synth_sta.sh <core.sv> <tag>}

R=/d/Home-Automation-SoC
RUNP=research/runs/RUN-0036-phase7-2026-12-01
RUN=$R/$RUNP
mkdir -p "$RUN/sta" "$RUN/logs"

SKY130_COMMIT=0fe599b2afb6708d281543108caf8310912f54af
WINPDK="//wsl\$/Ubuntu-24.04/root/.volare/volare/sky130/versions/$SKY130_COMMIT/sky130A"
WINLIB="$WINPDK/libs.ref/sky130_fd_sc_hd/lib/sky130_fd_sc_hd__tt_025C_1v80.lib"

NETLIST="$RUNP/sta/has_soc_gate_${TAG}.v"
YS="$RUNP/logs/synth_${TAG}.ys"

cd "$R" || exit 1

RTL=$(grep -v '^[[:space:]]*//' rtl/filelist.f | grep -v '^[[:space:]]*$' |
      sed "s|^rtl/rtl_top/riscv_core.sv$|$CORE|" | tr '\n' ' ')

sed -e "s|@RTL@|read_verilog -sv -Irtl/rtl_top $RTL|" \
    -e "s|@LIBERTY@|$WINLIB|g" \
    -e "s|@NETLIST@|$NETLIST|" \
    scripts/sta/synth_has_soc.ys > "$YS"

export PATH="/d/tools/oss-cad-suite/lib:/d/tools/oss-cad-suite/bin:$PATH"

echo "tag=$TAG"
echo "core=$CORE sha256=$(sha256sum "$CORE" | cut -d' ' -f1)"
echo "ys_sha256=$(sha256sum "$YS" | cut -d' ' -f1)"
echo "sdc_sha256=$(sha256sum constraints/timing_constraints/has_soc.sdc | cut -d' ' -f1)"
echo "start_utc=$(date -u +%Y-%m-%dT%H:%M:%SZ)"

yosys -s "$YS" > "$RUNP/logs/synth_${TAG}.log" 2>&1
echo "synth_exit=$?"
[ -f "$NETLIST" ] || { echo "no netlist"; exit 1; }

# Same post-processing as run_sta.js: OpenSTA rejects `wire signed`.
/d/tools/venv/Scripts/python.exe - "$NETLIST" <<'PY'
import re, sys
p = sys.argv[1]
s = open(p, encoding='utf8', errors='replace').read()
open(p, 'w', encoding='utf8', newline='\n').write(
    re.sub(r'\b(wire|reg|input|output|inout)\s+signed\b', r'\1', s))
PY

echo "unmapped_cells=$(grep -cE '^[[:space:]]+\\?\$[A-Za-z_][A-Za-z0-9_]*[[:space:]]' "$NETLIST" || true)"
echo "cells=$(grep -c '^  sky130_fd_sc_hd__' "$NETLIST" || true)"
echo "netlist=$(sha256sum "$NETLIST" | cut -d' ' -f1)"

MSYS_NO_PATHCONV=1 wsl bash /mnt/d/Home-Automation-SoC/$RUNP/rtl/run_sta.sh "$TAG"
echo "end_utc=$(date -u +%Y-%m-%dT%H:%M:%SZ)"