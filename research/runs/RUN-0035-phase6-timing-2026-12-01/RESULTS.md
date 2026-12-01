# RUN-0035 — Measured Results

Source DB: RUN-0033 `physical/leg1/cts_legal.odb`, sha256 `12eb9f98…`.
All timing uses `estimate_parasitics -placement` with `sky130hd/setRC.tcl`, the
same constraints (`clk` 20 ns) and the same macro Liberty as RUN-0033, before
and after the experiment. Coordinates are DEF microns.

## 1. Workstream 1 — where the −25.02 ns actually is

`02_all_violators.tcl` + `audit/classify_endpoints.js`:

| item | measured |
|---|---|
| violating setup endpoints | **1,541** |
| TNS / WNS | −21,833.3 ns / −25.02 ns |
| distinct startpoints | **24** |
| largest cone | `_57006_/Q`: **1,366 endpoints**, TNS −21,268.5 ns = **97.4 %** |

By endpoint class:

| endpoint class | endpoints | TNS (ns) | share | worst (ns) |
|---|---:|---:|---:|---:|
| flop `D` (`dfxtp_1`) | 1,457 | −21,676.7 | **99.3 %** | −25.02 |
| macro `addr0` | 84 | −156.6 | 0.7 % | −2.86 |
| macro `addr1`, `din0`, `csb*`, `web0`, `clk*` | 0 | 0 | 0 % | — |

So the macro-related hypotheses are quantified and small: **all** macro
endpoints together are 0.7 % of TNS. The macro problem that does exist is a
*slew* problem (see §3), not a setup-path problem.

### Worst-path composition (top 400 paths, `01_paths.tcl` + `classify_paths.js`)

| metric | median | max |
|---|---:|---:|
| slack | −23.28 ns | −25.02 ns |
| distinct instances (stages) | 73 | 79 |
| buffers in path | 16 | 20 |
| cell delay | **40.44 ns** | 42.10 ns |
| net delay | 0.79 ns | 0.84 ns |
| cell share of delay | **98 %** | — |
| start→end distance | 1,561 µm | 2,099 µm |
| launch clock insertion | 6.04 ns | 6.04 ns |
| capture−launch skew | 0.04 ns | range −0.06…0.14 |

Clock skew is **not** the cause (0.04 ns median). Logic depth is part of it
(73 stages), but the delay per stage is far above the ideal-wire result:

| measurement | WNS | source |
|---|---:|---|
| same netlist, ideal interconnect, no CTS (`RUN-0030`) | **+1.83 ns** | RUN-0030 `sta_ks.log` |
| same netlist, placement parasitics, legal CTS (5C) | −25.02 ns | RUN-0033 `sta1` |

The gap is implementation, not RTL function.

### The one cone, end to end

Worst path `_57006_/Q → _81063_/D`: 148 pins, 75 instances, arrival 50.79 ns,
required 25.77 ns, slack −25.02 ns. The 400 worst paths share a **109-pin
common prefix** and then diverge to 400 different `dfxtp_1` `D` pins.

Measured at the head of the cone:

| item | value |
|---|---|
| source flop location | (3,937.8, 4,008.1) µm |
| first load distance | ~1,097 µm |
| source net capacitance | **264 fF** |
| source pin slew | **2.44 ns** |
| cumulative buffer delay in path | 9.07 ns (16 buffers) |
| worst downstream pin slew | 2.98 ns |

A 1 ns input slew inflates every following cell's table lookup; the chain then
re-amplifies it through `clkbuf_1/_2` drivers at 200–260 fF. That is the
mechanism behind the 42 ns of cell delay, and it is what the experiment attacks.

## 2. Workstream 2 — architecture options, quantified before any change

`audit/macro_arch.js` over RUN-0033's 4,720-pin macro locality table (same DB):

| class | pins | nets | fanout/net (min/med/max) | distance med/p90/max (µm) | driver |
|---|---:|---:|---|---|---|
| `din0` | 2,560 | 643 | 1 / 2 / 50 | 1,581 / 4,290 / 5,696 | `buf_8` |
| `addr0` | 720 | 162 | 1 / 2 / 50 | 1,581 / 4,290 / 5,696 | `buf_8` |
| `addr1` | 720 | **18** | **35 / 36 / 45** | **3,417 / 5,540 / 7,438** | `buf_8` |
| `wmask0` | 320 | 80 | 1 / 2 / 50 | 1,581 / 4,290 / 5,696 | `buf_8` |
| `csb0` | 80 | **80** | **1 / 1 / 1** | 267 / 742 / 745 | `buf_12` |
| `csb1` | 80 | **80** | **1 / 1 / 1** | 157 / 736 / 745 | `nand2_1` |
| `web0` | 80 | 19 | 1 / 2 / 48 | 1,411 / 4,127 / 5,696 | `buf_8` |
| `clk0` / `clk1` | 80 each | **1 each** | 80 / 80 / 80 | 5,037 / 6,976 / 8,286 | `and2_1` |

What this rules in and out:

- **Bank-local decoding already exists.** Each `csb0/1` is its own net with
  fanout 1 and a driver within ≤745 µm; the RTL comparator per bank
  (`wr_bank == b_addr`) is already local. There is no central decoder to fix.
- **Address fanout segmentation / source replication** would target the 18
  `addr1` nets (35–45 loads over 3.4–7.4 mm) and the 162/643 `addr0`/`din0`
  nets. These are real, but their setup share is **0.7 %** of TNS; their
  measured problem is `max_slew`, which the repair experiment fixes directly.
- **Registered distribution** would add a cycle between address launch and the
  macro, changing the SRAM read/write timing contract. That is an RTL/spec
  change, not a physical optimization, and was not made.
- The **clock broadcast** (`clk0/1`, one net of 80 loads, 5.0–8.3 mm) is the
  source of the 6.04 ns insertion delay. With 0.04 ns skew it is a latency cost,
  not a setup cost.

## 3. Workstream 3 — the controlled experiment

One change: `repair_design -verbose` on the untouched legal post-CTS database,
same libs/SDC/RC/parasitics. No floorplan, macro, RTL or constraint change.
`physical/03_repair_experiment.tcl`, log `logs/03_repair_long.log`.

| metric | baseline | after repair | after legalize |
|---|---:|---:|---:|
| instances | 124,184 | 150,799 | 150,799 |
| design area (µm²) | 23,992,236 | 24,307,630 | 24,307,630 |
| utilization | 66 % | 67 % | 67 % |
| **WNS** | **−25.02 ns** | −13.81 ns | **−13.84 ns** |
| **TNS** | **−21,833.27 ns** | −12,285.75 ns | **−12,289.88 ns** |
| worst `max_slew` | 43.74 ns | — | **0.69 ns** |
| `max_slew` violators | 2,017 nets (resizer count) | — | 66 pins |
| `max_capacitance` violators | 3,409 nets (resizer count) | — | not re-counted |

Resizer actions: 762 instances resized, **26,615 buffers inserted on 5,128
nets**, 13.17 s. Area cost +315,394 µm² (+1.31 %).

Legality: the first `detailed_placement` needed 1,989,529 moves (average 17.1 µm,
max 432.2 µm, HPWL +3 %) and finished with **18** overlapping `buf_6` pairs
(`DPL-0033`). A second pass left **1**; a third pass left **0** —
`check_placement` clean (`logs/05_legalize3.log`, `P6L legal-after:` empty).
The final artifact is `physical/rep3/repaired_legal2.odb`, sha256 `c0e6c1b4…`.

Same-cone path effect (top-20 average, `path_classes_postrepair.json`):

| metric | baseline | after | change |
|---|---:|---:|---:|
| cell delay | 42.01 ns | 32.38 ns | −9.63 ns |
| net delay | 0.81 ns | 0.55 ns | −0.26 ns |
| buffer delay in path | 9.07 ns | 4.65 ns | −4.42 ns |
| stages | 77 | 82 | +5 |
| buffers | 16 | 18 | +2 |
| max slew | 2.98 ns | 1.46 ns | −1.52 ns |

The worst 400 endpoints are still the same `_57006_` cone: the experiment
removed the slew amplification but not the 82-stage depth.

## 4. Workstream 4 — next physical stage, and why routing was not attempted

Prerequisite for routing is a database that is legal **and** PDN-complete. The
existing databases are mutually exclusive:

| database | legal placement | PDN | standard cells |
|---|---|---|---|
| RUN-0033 `leg1/cts_legal.odb` | yes | **no** | yes |
| RUN-0035 `rep3/repaired_legal2.odb` | yes | **no** | yes |
| RUN-0034 `pdn1/pdn_macro.odb` | n/a (floorplan) | yes, 160/160 | **no** |

Adding the verified RUN-0034 platform PDN on top of the repaired, placed
database (`physical/06_pdn_on_repaired.tcl`, `logs/06_pdn.log`) connects
160/160 macro PG terminals but produces:

- **431 `PSM-0043` shorted shapes** against **123 distinct cell instances**,
  on met1 (112), met2 (7), met3 (7), met4 (105) and met5 (310);
- `PSM-0069` connectivity failure on **both** VDD and VSS.

The overlay artifact `physical/pdn1/pdn_platform.def` (sha256 `b30d3d78…`) is
therefore **rejected**. The cause is flow order: the cells were placed and
legalized on a database with no power grid, so the straps land on their pins.

Consequently routing was **not** attempted. `physical/04_route_prereq.tcl` is
written (legality/PG/track probes, one `global_route` with congestion report)
but not run, because its PG prerequisite fails. The next viable stage is a
PDN-first rebuild:

1. start from RUN-0034 `pdn1` (floorplan + verified macro PDN);
2. place (`global_placement` + `detailed_placement`) on that grid;
3. CTS, then `repair_design` with the post-placement parasitics (this run shows
   that pass is worth >11 ns of WNS);
4. only then `global_route`, extraction and DRC.

## Limitations

- All numbers are placement-parasitic estimates, not routed/extracted timing.
- No DRC/LVS/IR/signoff; no detailed route.
- The repaired database's netlist is logically unchanged (buffers/sizing only)
  but no formal equivalence proof was run.
- `report_clock_skew` still SIGSEGVs on this post-legalize database in this
  OpenROAD build; skew here is derived from the JSON clock paths (capture minus
  launch arrival), not from that command.
