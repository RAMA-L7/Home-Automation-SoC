# RUN-0036 — Phase 7: PDN-first physical rebuild, routing readiness, one RTL candidate

Date: 2026-12-01
Baseline commit: `90b974f` (RUN-0035). RUN-0032/0033/0034/0035 evidence and the
rejected RUN-0035 PDN overlay are preserved read-only and untouched.
Scope: build a valid PDN-first physical database, repair and legalize it,
audit routing readiness and route only if the gate passes, and investigate one
RTL timing candidate under identical synthesis/STA conditions. No SDC, timing
exception, Liberty, PDK, floorplan or macro-placement change; no RTL
integration; no routing/DRC/LVS/IR/signoff claim beyond what was actually run.

## Question

Phase 6 left one measured blocker: every legal database lacked a PDN, and adding
the verified platform PDN on top of a placed database shorted 431 shapes into
123 instances. Its recommended next stage was a PDN-first rebuild. Phase 7 had to
answer: does placing on top of the verified PDN produce a valid checkpoint, what
does the repair pass buy once the database is routable, does the design actually
route, and is the 82-stage `_57006_` cone fixable in RTL?

## Answer in one paragraph

**Yes to the checkpoint, and it is now routable.** RUN-0034's verified PDN
database contains 44,660 *unplaced* cells and the straps are special-net
geometry, not placement obstructions, so the flow order is the whole problem.
Placing on it is legal and keeps both power nets fully connected
(`p1`: −60.19 ns, 0 shorts), repair + re-place keeps them connected
(`p2b`: −19.21 ns), CTS is legal and connected (`cts1`: −18.86 ns), and one
post-CTS `repair_design` pass followed by detailed-placement-only legalization
gives a **legal, PDN-connected database at WNS −15.13 ns / TNS −12,616 ns**
(`rep2`, 150,875 instances, +1.31 % area over `cts1`) versus the Phase 5/6
baseline −25.02 / −21,829 ns — **+9.89 ns WNS and +9,214 ns TNS** under
identical constraints. Global route passes its prerequisite gate and runs, but
**does not converge**: 155,535 nets routed at 28.47 % average usage and a
residual congestion of 1,057,399 concentrated on met2/met4 — so the design is not
routed and no routed/DRC/LVS claim is made.
The post-repair path classes put the real cone on the **divider's magnitude
negate** (`ir → rf read mux → -rs1_val → div_dividend`, 82 stages, 32 inserted
buffers), not on an ALU comparator. Two RTL structures were generated from the
tracked RTL and measured under identical synthesis/STA: a log-depth comparator
(functional pass, 201,299 checks/0 errors, ideal-wire WNS +1.8265 → +0.1854 ns)
and a log-depth divider negate (+1.0292 ns). **Both are rejected and nothing is
integrated** — ideal-wire WNS is limited by the JTAG input path, so that
protocol cannot adjudicate this cone.

## Results

| # | Workstream | Result |
|---|---|---|
| 1 | PDN-first rebuild | `p0`→`p1`→`p2b`→`cts1`→`rep2`, every checkpoint legal; VDD/VSS connected at every stage; **0 shorts** (Phase 6 overlay: 431) |
| 2 | Routing readiness | gate PASS (legality, VDD, VSS, 6 track grids); pin-access checker **unavailable**; global route ran, routed 155,535 nets but ended **GRT-0116 with congestion** (1,057,399 residual, met2/met4) |
| 3 | Timing | `rep2` **WNS −15.13 ns / TNS −12,616 ns** vs baseline −25.02 / −21,829; cost +26,476 cells, +1.31 % area |
| 4 | Path analysis | post-repair cone = divider magnitude negate (`core.div_a_mag`), 82 stages, 32 buffers, 98 % cell delay |
| 4 | RTL candidates | `cmp32` comparator (201,299 checks/0 errors) and `divneg` negate: both **regress** ideal-wire WNS (+0.1854 / +1.0292 vs +1.8265) → **rejected, not integrated** |
| 5 | Rejections recorded | probe cells as buffers (276 shorts), post-CTS global re-place (−12 ns), and the RTL candidate — all kept with logs |

## Contents

| path | what it is |
|---|---|
| `RESULTS.md` | measured tables for every stage, the two flow rejections and the RTL verdict |
| `manifest.md` | inputs, hashes, tools, artifacts |
| `commands.md` | exact commands, including the `setsid` requirement |
| `physical/01_probe_pdn_db.tcl` | input audit: 44,660 unplaced cells, 0 obstructions, 160/160 macro PG |
| `physical/02_place_on_pdn.tcl` | global + detailed placement on the PDN database |
| `physical/03_repair_replace.tcl` | pre-CTS `repair_design` + re-place, `set_dont_use` probe cells, `global_connect` |
| `physical/04_cts_on_pdn.tcl` | CTS with RUN-0033's options, then DPL |
| `physical/05_postcts_repair_legal.tcl` | post-CTS `repair_design`, then detailed-placement-only legalization loop |
| `physical/06_route_prereq.tcl` | prerequisite gate + one `global_route` with congestion report |
| `physical/06a_track_probe.tcl` | why the gate needs `getTrackGrids` (no `getTech getTracks`) |
| `physical/07_paths.tcl` | worst-path extraction for the final database |
| `physical/07_shorts_probe.tcl`, `08_master_hist.tcl` | diagnosis of the probe-cell shorts |
| `rtl/cmp32.sv`, `rtl/tb_cmp32.sv` | candidate comparator and its 201k-check testbench |
| `rtl/make_variant.js` | generates the core variant from tracked RTL (2 exact replacements) |
| `rtl/riscv_core_cmp.sv` | generated variant (never hand-edited) |
| `rtl/run_synth_sta.sh`, `rtl/run_sta.sh` | identical-template synthesis and identical-condition STA |
| `logs/` | every OpenROAD, Yosys, iverilog and OpenSTA log referenced above |
| `audit/` | path classes, JSON path dumps, analysis scripts |

## Reproduce

See `commands.md`. Stages are independent OpenROAD invocations that read the
previous stage's `.odb`; `PHYS_TAG` and `IN_ODB` select directories and inputs.

## What is not claimed

- No detailed route, no SPEF/extraction, no DRC, no LVS, no IR-drop, no signoff.
  Global route assigns gcell tracks; every timing number is
  `estimate_parasitics -placement`.
- Pin access was **not** checked: this build has no `check_pin_access`.
- The repaired netlist is logically unchanged (buffers/sizing only) but no
  formal equivalence run was made. The RTL candidates were verified only in
  their unit form (candidate A by a 201k-vector testbench; candidate B by
  construction, `-x == ~x + 1`, with no unit test written) and were rejected on
  timing before any integration, so the tracked RTL is unchanged.
- `report_clock_skew` still SIGSEGVs on post-legalize databases in this build;
  no skew number is reported here.
