# RUN-0032 Commands

Environment: Windows checkout at `D:\Home-Automation-SoC`, executed inside
WSL2 `Ubuntu-24.04` with the OpenROAD build at `/mnt/d/tools/openroad`.

## 0. Derived macro Liberty (once)

```bash
SRC=/root/.volare/volare/sky130/versions/0fe599b2afb6708d281543108caf8310912f54af/sky130A/libs.ref/sky130_sram_macros/lib/sky130_sram_2kbyte_1rw1r_32x512_8_TT_1p8V_25C.lib
RUN=/mnt/d/Home-Automation-SoC/research/runs/RUN-0032-macro-feasibility-2026-11-30
sed 's/max_transition *: *0.04;/max_transition       : 0.5;/' "$SRC" > "$RUN/lib/sky130_sram_2kbyte_1rw1r_32x512_8_TT_1p8V_25C_derived.lib"
sha256sum "$SRC" "$RUN/lib/sky130_sram_2kbyte_1rw1r_32x512_8_TT_1p8V_25C_derived.lib"
# expect 86563847… (source) and 0ecbaab9… (derived)
grep -c "max_transition *: *0.04" "$RUN/lib/"*_derived.lib   # expect 0
grep -c "max_transition *: *0.5"  "$RUN/lib/"*_derived.lib   # expect 4 (1 default + 3 buses)
```

## 1. Macro view compatibility

```bash
cd /mnt/d/Home-Automation-SoC
P=/root/.volare/volare/sky130/versions/0fe599b2afb6708d281543108caf8310912f54af/sky130A/libs.ref/sky130_sram_macros
node research/runs/RUN-0032-macro-feasibility-2026-11-30/audit/macro_views.js \
  --lef "$P/lef/sky130_sram_2kbyte_1rw1r_32x512_8.lef" \
  --lib "$P/lib/sky130_sram_2kbyte_1rw1r_32x512_8_TT_1p8V_25C.lib" \
  --verilog "$P/verilog/sky130_sram_2kbyte_1rw1r_32x512_8.v" \
  --gds "$P/gds/sky130_sram_2kbyte_1rw1r_32x512_8.gds" \
  --netlist build/sta/has_soc_gate.v \
  --placeholder-lef physical/macro_placeholders/sram.lef \
  --json research/runs/RUN-0032-macro-feasibility-2026-11-30/audit/macro_views.json
```

## 2. Fanout histograms

```bash
D=research/runs/RUN-0032-macro-feasibility-2026-11-30
node $D/audit/def_fanout.js $D/physical/fp1/placed.def   --json $D/audit/fanout_placed.json
node $D/audit/def_fanout.js $D/physical/fp1/repaired.def --json $D/audit/fanout_repaired.json
```

## 3. Physical flow (per stage, as executed)

```bash
RUN=/mnt/d/Home-Automation-SoC/research/runs/RUN-0032-macro-feasibility-2026-11-30
OR=/mnt/d/tools/openroad/bin/openroad
cd $RUN

PHYS_TAG=fp1 $OR -no_init -no_splash -exit -threads 8 \
  -log $RUN/logs/floorplan.log -metrics $RUN/logs/floorplan_metrics.json \
  $RUN/physical/01_floorplan.tcl

PHYS_TAG=fp1 $OR -no_init -no_splash -exit -threads 8 \
  -log $RUN/logs/place.log -metrics $RUN/logs/place_metrics.json \
  $RUN/physical/02_place.tcl

PHYS_TAG=fp1 $OR -no_init -no_splash -exit -threads 8 \
  -log $RUN/logs/asshipped.log $RUN/physical/02b_asshipped_sta.tcl

PHYS_TAG=fp1 $OR -no_init -no_splash -exit -threads 8 \
  -log $RUN/logs/repair.log -metrics $RUN/logs/repair_metrics.json \
  $RUN/physical/03_repair.tcl

PHYS_TAG=fp1 $OR -no_init -no_splash -exit -threads 8 \
  -log $RUN/logs/cts.log -metrics $RUN/logs/cts_metrics.json \
  $RUN/physical/04_cts.tcl
```

Or all of the above in dependency order:

```bash
bash $RUN/scripts/run_physical.sh
```

## 4. Checks used to accept a stage

```bash
grep -E "STAGE_FLOORPLAN (PASS|FAIL)"   logs/floorplan.log
grep -E "DPL-0033"                      logs/place.log      # expect no match
grep -E "REPAIR-STAGE PASS"             logs/repair.log
grep -E "CTS-STAGE PASS"                logs/cts.log
```

## 5. Web checks for the 0.04 ns provenance (2026-11-30)

* OpenRAM issue #298 — `index_1("0.00125, 0.005, 0.04")` named as the source of
  the pin `max_transition`; closed by PR #306.
* OpenRAM PR #306, commit `3cbe56ad50021d441fb203e89acca66c44f376da`, merged
  2026-10-16 — emits `max(OPTS.max_transition, slews[-1])`.
* OpenROAD `RSZ-0090` (OpenLane #1982) — best achievable transition ~0.069–0.098 ns.
