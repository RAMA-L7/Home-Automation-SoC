# RUN-0032 Manifest — macro feasibility and real-macro physical attempt

Run id: `RUN-0032-macro-feasibility-2026-11-30`
Date: 2026-11-30 (post-deadline research; original deadline 2026-11-28T12:17:36Z)
Baseline commit: `920d9b40cac4bcb8d4d483350926ec2fdfea414b` (unchanged, not pushed)
Working tree: only additive files from this run plus pre-existing untracked files;
no tracked file outside the report/doc updates below was modified.

## Tooling

| item | value |
|---|---|
| OpenROAD | `/mnt/d/tools/openroad/bin/openroad`, version string `bazel-nostamp` |
| OpenSTA | `/mnt/d/tools/opensta/bin/sta` (RUN-0031 evidence) |
| Yosys | `D:/tools/oss-cad-suite/bin/yosys.exe` (netlist already built) |
| OS | Windows 11 + WSL2 `Ubuntu-24.04` |
| PDK | volare `sky130` version `0fe599b2afb6708d281543108caf8310912f54af` (`sky130A`) |
| platform | `/mnt/d/tools/OpenROAD-flow-scripts/flow/platforms/sky130hd` |

## Inputs and hashes (sha256)

| input | path | sha256 |
|---|---|---|
| gate netlist | `build/sta/has_soc_gate.v` | `474922a079f21b1080c3a980bd90fa142ee8d94e9b1e19dcbb18b1b0aaba67bd` |
| macro LEF (real) | `…/libs.ref/sky130_sram_macros/lef/sky130_sram_2kbyte_1rw1r_32x512_8.lef` | `e35072ac14a991285619477f13c80fd3837e76ef7ed354ae6ab80d9232ce7a2e` |
| macro Liberty (as shipped) | `…/lib/sky130_sram_2kbyte_1rw1r_32x512_8_TT_1p8V_25C.lib` | `8656384775f5e10b44bed97b7193dd3188ce8cd60b7c8e02a5a4ad9e35ed03ba` |
| macro Liberty (derived, 0.04→0.5) | `lib/sky130_sram_2kbyte_1rw1r_32x512_8_TT_1p8V_25C_derived.lib` | `0ecbaab921c7bbfe6e46b8bedd4df2a7eb1ffbd37692271a1291705be44bf13d` |
| physical SDC | `physical/config/physical_constraints.sdc` | `ddd021c9c62751a3d881c1ea7d300f7f2aed3b91217301db87659631afbd3db7` |
| macro GDS | `…/gds/sky130_sram_2kbyte_1rw1r_32x512_8.gds` | recorded in `audit/macro_views.json` |
| macro Verilog model | `…/verilog/sky130_sram_2kbyte_1rw1r_32x512_8.v` | recorded in `audit/macro_views.json` |

The derived Liberty exists only in this directory. The PDK copy is untouched;
`sha256` above is the shipped file, so the deviation is auditable.

## Scripts

| script | purpose |
|---|---|
| `physical/physical_config.tcl` | paths, grid, die, provenance constants |
| `physical/01_floorplan.tcl` | real-macro floorplan, macro grid, row cutting, pin placement |
| `physical/02_place.tcl` | global + detailed placement, pre-repair STA/DRV report |
| `physical/02b_asshipped_sta.tcl` | same placed DB with the as-shipped 0.04 ns Liberty |
| `physical/03_repair.tcl` | `repair_design` buffer insertion, before/after DRV + timing |
| `physical/04a_cts_build.tcl` | CTS tree + clock-net repair + post-CTS report |
| `physical/04b_cts_legalize.tcl` | re-legalize after CTS, final post-CTS report |
| `physical/04_cts.tcl` | original combined stage (kept; superseded by 4a/4b) |
| `scripts/run_physical.sh` | runs stages in dependency order |
| `audit/macro_views.js` | LEF/Liberty/Verilog/netlist/placeholder compatibility |
| `audit/def_fanout.js` | fanout histogram from DEF `NETS` |

## Artifacts

The DEF/ODB files below are **not committed**: together they are ~150 MB and
they are regenerable with `scripts/run_physical.sh`. They stay in the working
tree under `physical/fp1/` and are ignored by `.gitignore`
(`research/runs/*/physical/*/`). Logs, scripts, audit JSON and the derived
Liberty are committed.

| artifact | bytes | note |
|---|---|---|
| `physical/fp1/floorplan.def` / `.odb` | 6.98 MB / 28.5 MB | stage 1 |
| `physical/fp1/placed.def` / `.odb` | 8.39 MB / 28.5 MB | stage 2 |
| `physical/fp1/repaired.def` / `.odb` | 20.0 MB / 67.2 MB | stage 3 |
| `physical/fp1/cts_unlegalized.def` / `.odb` | 20.1 MB / 68.2 MB | stage 4a |
| `physical/fp1/cts.def` / `.odb` | — | **not produced**: stage 4b legalization did not complete |
| `logs/*.log`, `logs/*_metrics.json` | — | full tool output per stage |
| `audit/macro_views.json` | — | pin-level view matrix |
| `audit/fanout_placed.json`, `audit/fanout_repaired.json` | — | fanout histograms |

The `.odb` files are large; they are evidence, not inputs to any published
baseline, and can be regenerated with `scripts/run_physical.sh`.
