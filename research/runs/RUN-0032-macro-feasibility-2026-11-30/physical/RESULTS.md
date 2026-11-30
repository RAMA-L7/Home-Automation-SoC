# RUN-0032 — Measured Physical Results (real SRAM macro, 50 MHz netlist)

All numbers below were produced by the scripts in this directory and are
reproducible with `scripts/run_physical.sh` (WSL OpenROAD `bazel-nostamp`).
Every stage used the same netlist (`build/sta/has_soc_gate.v`), the same clock
(`sys_clk`, 20 ns, in `physical/config/physical_constraints.sdc`), the same
standard-cell library and the same wire RC (`sky130hd/setRC.tcl`).

**None of this is signoff.** Parasitics are placement estimates (no routing, no
SPEF), the clock in stages 1-3 is ideal, and I/O paths are unconstrained.

## Stage 1 — floorplan with the real macro

| item | value |
|---|---|
| instances / macros / missing masters | 44,740 / 80 / 0 |
| macro | `sky130_sram_2kbyte_1rw1r_32x512_8`, 683.1 × 416.54 µm, `CLASS BLOCK` |
| arrangement | 10 × 8 grid, 20 µm channels, bottom band |
| die / core | 7300 × 5000 µm / 7270 × 4980 µm |
| effective utilization | 63.7 % (macro-dominated) |
| rows cut around macros | 1,830 → 14,280 |
| I/O pins placed | 49 (47 with sink) |
| result | `STAGE_FLOORPLAN PASS` |

Log: `logs/floorplan.log`; artifacts: `physical/fp1/floorplan.{def,odb}`.

## Stage 2 — placement (before any repair)

| item | value |
|---|---|
| movable / fixed / dummy | 44,660 / 80 / 290 |
| legalized HPWL | 15,364,069 µm |
| check_placement | no DPL-0033 (legal) |
| **WNS (setup)** | **−62.27 ns** |
| **TNS** | **−202,361 ns** |
| worst hold slack | −0.02 ns |
| max-slew violations | 21,335 |
| max-capacitance violations | 7,481 |
| total violated pin rows | 28,816 |

Log: `logs/place.log`; artifacts: `physical/fp1/placed.{def,odb}`;
histogram: `audit/fanout_placed.json`.

### 2b — same database, as-shipped 0.04 ns macro Liberty

| library | total rows | slew rows | cap rows | WNS | TNS |
|---|---|---|---|---|---|
| as-shipped (0.04) | 28,816 | 21,335 | 7,481 | −62.27 ns | −202,361 ns |
| derived (0.5) | 28,816 | 21,335 | 7,481 | −62.27 ns | −202,361 ns |

Identical. At placement scale the macro transition limit is not what makes the
design fail: 1,870 macro-pin rows violate the 0.04 limit, and 1,764 of the same
pins still violate the relaxed 0.5 limit. The limit change is justified by the
library artifact (see `reports/MACRO_ELECTRICAL_FEASIBILITY_2026-11-30.md`) but
it moves no physical metric. Log: `logs/asshipped.log`.

## Stage 3 — buffer insertion (`repair_design`), broad fanout splitting

| item | before | after |
|---|---|---|
| buffers inserted | — | **77,788** in 7,664 nets |
| resized instances | — | 19 |
| nets / connections | 50,208 / 159,303 | 127,996 / 314,879 |
| nets with ≥ 64 pins | 63 | **2** (both clock: `apb_bridge.clk` 3,506 pins, `sys_clk`) |
| max data-net fanout | 3,506 (clock) | 3,506 (clock only; data nets ≤ 63) |
| max-slew violations | 21,335 | **1,418** |
| max-capacitance violations | 7,481 | **0** |
| WNS | −62.27 ns | **−15.57 ns** |
| TNS | −202,361 ns | **−11,437 ns** |
| design area | 23,086,526 µm² | 23,971,059 µm² (+3.8 %) |

The residual 1,418 rows are 1,370 macro input pins (limit 0.50 ns) plus 48
standard-cell pins (limit 1.50 ns). Worst residual slew is `addr1[8]` at
29.89 ns — 60× the relaxed limit. So automated fanout splitting fixes the
standard-cell class completely and the macro-pin class not at all: those pins
sit at the end of long paths from the banked-macro cluster, and adding buffers
in series cannot recover 30-100 ns of wire delay at 20 ns period.

Log: `logs/repair.log`; artifacts: `physical/fp1/repaired.{def,odb}`;
histogram: `audit/fanout_repaired.json`; buffers are standard cells only, no
macro electrical limit was modified by this stage.

## Stage 4 — CTS

CTS is split into 4a (build the tree) and 4b (legalize and report) because the
combined stage was observed spending >19 min after the tree was built without
flushing further log output; the split attributes the time instead of guessing.

4a (`04a_cts_build.tcl`, `logs/cts_build.log`):

| item | value |
|---|---|
| clock buffers | `clkbuf_2/4/8`, root `clkbuf_8` |
| clock nets created | 125 |
| setup skew | **−2.04 ns** |
| design area | 23,995,954 µm² (66 %) |
| WNS / TNS (propagated clock, placement parasitics) | **−15.34 ns / −11,089.74 ns** |
| result | `CTS-BUILD PASS` |

4b (`04b_cts_legalize.tcl`, `logs/cts_legalize.log`) re-legalizes placement after
CTS inserted buffers and re-reports. The first combined attempt failed
`check_placement` (`DPL-0033`: 419 overlaps, 129 off-row, 79,644 site-alignment
errors) precisely because CTS buffers were not legalized; that is what 4b fixes.

**4b did not complete within this run.** `detailed_placement` on the
122k-instance post-CTS database produced no log output across two attempts
(13 min and 11 min at ~100 % CPU) and was stopped; the combined stage stalled
the same way for >19 min after the tree was built. OpenROAD's `-log` sink is internally buffered, so there is no
partial progress to show. Consequently there is **no legal post-CTS database and
no `cts.odb`**; the post-CTS timing above is measured on the unlegalized tree
(placement legality only affects wirelength estimates, not the reported tree
topology or skew). This is a time-boxed stop, not a passing checkpoint.

No routed or extracted timing is claimed: clock and data parasitics are still
placement estimates, so −15.34 ns is a pre-route, pre-PDN number.

## What this establishes

1. The real macro integrates: 80 instances, real LEF, legal floorplan and legal
   placement, 0 missing masters, 0 unresolved pins.
2. The design is not physically feasible at 20 ns with this floorplan. WNS is
   −62 ns before repair and −15.6 ns after; 1,370 macro pins still violate even
   the relaxed slew limit.
3. The 0.04 → 0.5 ns library fix is correct and harmless but physically
   irrelevant: identical violation counts at placement.
4. Fanout splitting is broadly applicable to the standard-cell class
   (77,788 buffers, 0 capacitance violations left) but cannot fix macro-pin
   loading; that needs architecture/floorplan work.
