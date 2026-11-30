# RUN-0033 — Measured Results

All numbers come from the scripts in this directory and the logs in `logs/`.
The 5B databases were read only. Placement parasitics are estimates
(`estimate_parasitics -placement`, `sky130hd/setRC.tcl`); no route, no SPEF.

## A1 — macro input pins vs driver distance

`01_macro_locality.tcl` on `RUN-0032/physical/fp1/repaired.odb`.

| class | pins | violating | dist median (µm) | dist max (µm) |
|---|---|---|---|---|
| addr1 | 720 | 720 | 3,417 | 7,437 |
| addr0 | 720 | 450 | 1,581 | 5,696 |
| wmask0 | 320 | 200 | 1,581 | 5,696 |
| din0 | 2,560 | 0 | 1,581 | 5,696 |
| csb0/csb1/web0 | 240 | 0 | ≤1,410 | ≤5,696 |
| clk0/clk1 | 160 | 0 | 4,662–5,036 | 8,286 |
| **all** | **4,720** | **1,370** | **2,017** | **8,286** |

Violating pins: median 3,151 µm, mean 3,175 µm, max 7,438 µm.
Clean pins: median 1,142 µm, mean 1,844 µm. Pearson r(distance, slew) = 0.725.

| distance bucket | pins | violating | rate |
|---|---|---|---|
| 0–500 µm | 1,049 | 46 | 4.4 % |
| 500–1,000 µm | 698 | 51 | 7.3 % |
| 1,000–2,000 µm | 528 | 205 | 38.8 % |
| 2,000–4,000 µm | 1,557 | 656 | 42.1 % |
| 4,000–9,000 µm | 888 | 412 | 46.4 % |

Worst: `sram_inst.g_bank[0].u_macro/addr1[8]`, 7,129 µm Manhattan from
`fanout5098` (`buf_8`), slew 29.89 ns.

## A2 — load-end repeaters (control)

`02_local_repeaters.tcl`: 1,370 × `buf_8` inserted before each failing pin,
placed in the channel 8 µm below it (mean pin distance ≈10 µm).

| metric | before | after |
|---|---|---|
| WNS | −15.57 ns | −15.57 ns |
| TNS | −11,437.44 ns | −11,437.43 ns |
| area | 23,971,059 µm² | 23,991,628 µm² (+0.09 %) |

## A3 — distributed repeater chain

`03_repeater_chain.tcl`, four pins rebuilt as private chains.

| pin | baseline | K | stage | result |
|---|---|---|---|---|
| bank[0]/addr1[8] | 29.89 ns | 4 | 1,272 µm | clean |
| bank[0]/addr1[7] | 29.84 ns | 8 | 634 µm | clean |
| bank[19]/addr1[8] | 29.85 ns | 16 | 297 µm | clean |
| bank[19]/addr1[7] | 29.80 ns | 32 | 148 µm | clean |

Violating rows stay 1,418 → 1,419 because the first repeater's input becomes a
standard-cell violation: the source-side net must be re-driven, not just the
load.

## B1 — where post-repair cells sit

`audit/row_capacity.js`:

| DEF | cells | off-row origin | inside macro rect |
|---|---|---|---|
| placed | 44,660 | 0 | 0 |
| repaired | 122,448 | 77,766 | 54,723 |

Coordinate stacking is not the issue: 66 shared sites, max stack 2
(`def_placement_repaired.json`).

## B2 — instrumented DPL stall

`04_dpl_diagnose.tcl`, pre-CTS repaired DB, ext4 copy, unbuffered stdout:

```
Iteration | Total Violations | Illegal Cells | Illegal Sites
        0 |           679522 |         51056 |        388515
       10 |           519539 |         43471 |        331700
       20 |           493508 |         43520 |        322145
```

Flat 2.12 GB RSS, 100 % of one core, stopped at ~5 min. Illegal cells are
asymptotic at ~43.5 k.

## B3 — global re-placement recovery

`04b_replace_after_repair.tcl`:

| step | time | outcome |
|---|---|---|
| `global_placement -density 0.30` | 63 s | buffers leave macro blockages |
| `detailed_placement` | 8.3 s | legal (`check_placement` clean) |
| timing | — | WNS −25.34 ns, TNS −22,383 ns, 10,497 rows |

## B4 — legal CTS database

`07_cts_on_legal.tcl` on the legal DB:

| step | time | outcome |
|---|---|---|
| CTS + clock repair | 8 s | skew −2.37 ns (pre-legalize) |
| `detailed_placement` | 9.9 s | legal |
| re-read (`08`) | — | 124,184 instances, WNS −25.02 ns, TNS −21,833 ns, hold +0.12 ns, 10,500 rows |

Artifacts `physical/leg1/cts_legal.{def,odb}` (ODB local only).
Post-legalize `report_clock_skew` SIGSEGVs in this OpenROAD build; artifacts are
written before any reporting.

## C — CTS quality

| item | value |
|---|---|
| roots | `clk`, `clk_regs`, `apb_bridge.clk`, `apb_bridge.clk_regs` |
| CTS buffers | 125 + 1,377; max depth 17 |
| sinks | 3,514 register CLK, 80 macro clk0, 80 macro clk1 |
| avg sink wire | 5,555.79 µm (macros), 3,233.20 µm (registers) |
| insertion delay | 5.01 – 7.19 ns |
| worst skew | 2.10 ns (fall→fall) |
| setup skew | −2.04 ns (5B), −2.37 ns (5C legal input) |
| hold | +0.11 / +0.12 ns |

## D — PDN

| item | value |
|---|---|
| macro PG iterms on a net | 160 / 160 |
| platform PDN | pdngen OK, PSM-0040 connected, **0/80** macros touch a rail |
| rail-strap attempt | PSM-0043 met4 VDD↔VSS shorts, PSM-0069 failed, rejected |

Routing, IR, SPEF, DRC/LVS: not attempted.
