# Electrical Design-Rule Audit — has_soc, 50 MHz mapped netlist (RUN-0031)

Date: 2026-11-29. Predecessor: `reports/TIMING_CLOSURE_2026-11-27.md` §11 (RUN-0030,
setup WNS +1.8265 ns, TNS 0). This report answers the first four items of the
Phase 5 brief: audit the 3,083 max-slew/max-cap violations, identify the exact
SRAM address-pin clusters, determine their cause, and check the macro
view/integration assumptions. **No RTL, constraint, library or netlist change was
made.**

| Question | Answer |
|---|---|
| Violating pins | **3,002 distinct pins**, reported as **3,083 rows** = 3,002 max-slew + 81 max-capacitance (the 81 are pins that violate both checks) |
| Distinct nets responsible | **94** (all 3,083 pins attributed, 0 unresolved) |
| Pins on SRAM/TCM macro inputs | **1,760** (59 %), all `addr0`/`addr1`/`wmask0`, all against a **0.04 ns** limit |
| Pins on standard cells | **1,242** distinct (41 %), high-fanout control/data nets, limits 0.04–1.51 ns |
| Nets with fanout ≥ 64 | **61 of 94** |
| Largest single cause | `core.pc[10:2]` — one `clkbuf_1` output per bit driving 80 macro address pins, **8.59 ns** transition at the pin |
| Can buffering meet the 0.04 ns macro limit? | **Only one macro pin per buffer.** Every clock buffer fails at every fanout; `buf_16` passes at fanout 1 alone and `inv_16` at ≤2. That is ≈1,760 buffers sitting exactly at the limit with zero margin, before wire capacitance |
| Is 3,083 the true count? | **No, it is a floor** — a `din0` pin measured at 3.3764 ns is not reported, because the macro declares a limit only on `addr0`/`addr1`/`wmask0` |

## 1. Inputs and method

Inputs are exactly the RUN-0030 gate:

| Item | Value |
|---|---|
| Netlist | `build/sta/has_soc_gate.v`, sha256 `474922a0…` (built 2026-11-28 00:34:53) |
| Design-rule report | `research/runs/RUN-0030-…/logs/postfix/design_rules.rpt.gz`, sha256 `8f521055…` (generated 00:35:51 by `scripts/sta/has_soc_path_analysis.tcl`) |
| SDC | `constraints/timing_constraints/has_soc.sdc`, sha256 `6abd7b41…` (20 ns `sys_clk`, 100 ps setup uncertainty) |
| Libraries | `sky130_fd_sc_hd__tt_025C_1v80.lib`, `sky130_sram_2kbyte_1rw1r_32x512_8_TT_1p8V_25C.lib` |
| Tool | OpenSTA 3.1.0, ideal clock, **no SPEF** — load model is fanout + liberty pin caps |

The report alone gives per-pin `limit / slew / slack` with no topology. The
netlist alone gives topology with no electrical numbers. `audit/audit_drvs.js`
joins them: it parses the gate netlist to bit level (buses, concatenations,
`assign` aliases), resolves every reported pin to the net that drives it, and
attributes fanout, driver cell and load mix. **All 3,083 pins resolved**, which
also proves the report and the netlist are the same build.

`probe/` adds a controlled measurement — a flat module with one net per
(driver cell × fanout) combination, each net driving that many macro `addr1[0]`
pins, read by the same libraries. Its OpenSTA script and log are kept under
`logs/` so the repository's ignore rules publish them. It is optimistic by construction — no wire
capacitance, 0.01 ns input transition — so any limit it cannot meet cannot be
met by buffering at all.

## 2. What the 3,083 violations are

By violation row, owner and enforced limit (the 81 capacitance rows sit on 81
of the same pins, so the distinct-pin total is 3,002):

| Owner | Check | Limit | Rows |
|---|---|---:|---:|
| SRAM/TCM macro pin | max slew | 0.04 ns | **1,760** |
| Standard cell | max slew | 1.50 ns | 1,175 |
| Standard cell | max slew | 1.51 ns | 49 |
| Standard cell | max slew | 1.49 ns | 18 |
| Standard cell | max capacitance | 0.16 / 0.17 / 0.18 pF | 47 |
| Standard cell | max capacitance | 0.09 / 0.13 pF | 29 |
| Standard cell | max capacitance | 0.04 / 0.05 / 0.15 pF | 5 |

| Total | | | **3,083 rows / 3,002 pins** |

The macro pins break down by bus:

| Macro bus | Banks driven per bit | Pin transition | Limit | Violating pins |
|---|---:|---:|---:|---:|
| `addr1[8:0]` (fetch address, driven by `core.pc`) | 80 (64 SRAM + 16 TCM) | 8.59 ns | 0.04 | 720 |
| `addr0[8:0]` (APB address) | 64 SRAM / 16 TCM | 5.07 ns | 0.04 | 720 |
| `wmask0[3:0]` (byte write mask) | 64 SRAM / 16 TCM | 5.81 ns | 0.04 | 320 |

No `din0`, `clk0/1`, `csb0/1` or `web0` pin appears in the report at all.

## 3. Where they come from — 94 nets

Fanout is the net's total pin count including its driver, so a "65" is one
driver plus 64 macro loads — the same counting that makes `core.pc[2]` the
86-load net quoted in RUN-0030.

| Net family | Nets | Violating pins on these nets | Fanout | Driver | Limit | Worst slew |
|---|---:|---:|---|---|---:|---:|
| `core.pc[10:2]` → macro `addr1` | 9 | 784 | 86–87 | `clkbuf_1` | 0.04 | 8.59 |
| `addr0`/`wmask0` → 64-bank SRAM group | 13 | 858 | 65 | `mux2_1`, `nand2b_1` | 0.04 | 5.81 |
| `addr0`/`wmask0` → 16-bank TCM group | 13 | 208 | 17 | `mux2_1`, `nand2b_1` | 0.04 | 1.48 |
| Nets feeding macro `din0`/`web0` (rows are on the `and2_1`/`inv_1` driver, not the macro pin) | 33 | 68 | 65–67 | `and2_1`, `inv_1` | 0.16–0.18 pF | 4.17 |
| Standard-cell control/data nets | 26 | 1,165 | 23–85 | `clkbuf_1`, `mux2_1`, `nor2/3/4_1` | 0.04–0.17 | 5.15 |

Limits in this table are as printed by the report: transition limits in ns
(0.04 and 1.5), capacitance limits in pF (0.13–0.18). Where a net has both
kinds of row, the column shows the tightest of the two; per-pin detail is in
`audit.json`.

The pin column counts violation rows on the net, including the driver's own
rows: a driver output can contribute a slew row and a capacitance row, so a
64-bank `addr0` net shows 66 rows (64 macro pins + 2 driver rows) on a 65-pin
net. Across the design 81 driver pins carry both checks, which is why the rows
sum to 3,083 and the distinct pins to 3,002. The exact macro-pin totals are in
§2 (720 + 720 + 320).

The ten worst nets:

| Net | Violating pins | Fanout | Driver | Worst slew | Limit |
|---|---:|---:|---|---:|---:|
| `core.pc[2]` | 88 | 87 | `clkbuf_1 _77107_/X` | 8.59 | 0.04 |
| `core.pc[5]` … `core.pc[10]` (8 nets) | 87 each | 86 | `clkbuf_1` | 8.53–8.54 | 0.04 |
| `core.state[4]` | 86 | 85 | `clkbuf_1 _77118_/X` | 3.34 | 0.13 |
| `apb_bridge.wdata_q[0]` | 74 | 73 | `clkbuf_1 _48547_/X` | 2.28 | 0.13 |
| `core.shamt[2]` | 74 | 73 | `mux2_1 _41674_/X` | 2.06 | 0.17 |
| `core.shamt[1]` | 72 | 71 | `mux2_1` | 2.01 | 0.17 |
| `core.shamt[0]` | 68 | 67 | `mux2_1` | 1.97 | 0.17 |
| `_04033_` (= `wmask0[0]`) | 66 | 65 | `nand2b_1 _81143_/Y` | 5.81 | 0.04 |
| `_03992_` (= `addr0[0]`) | 66 | 65 | `mux2_1 _43799_/X` | 5.07 | 0.04 |

Fanout histogram over the 94 nets: 14 nets at 16–31, 17 at 32–47, 2 at 48–63,
51 at 64–79, 10 at 80–95. **61 of 94 nets have a fanout of at least 64 pins
(≥63 loads), with no buffer tree anywhere between driver and loads.**

## 4. Root-cause classification

**C1 — fetch address has no buffer tree (dominant).** Each `core.pc` bit leaves a
single `clkbuf_1` and reaches 80 macro `addr1` pins plus 6–7 logic pins. At
0.00689 pF per macro input, that is ≈0.55 pF from a `clkbuf_1`, giving 8.59 ns at
the pin. This is the same net RUN-0030 identified as 4.87 ns of the critical
path; the electrical violation and the timing path share one cause. It is a
mapping-topology gap (Yosys performs no buffer insertion), not a logic-depth or
RTL problem.

**C2 — bank address and write-mask buses are unbuffered too.** `addr0` and
`wmask0` come from `mux2_1`/`nand2b_1` outputs driving 64 SRAM banks (65-pin
nets, 5.07/5.81 ns) and, separately, 16 TCM banks (17-pin nets, 1.28/1.48 ns).
The 64-bank and 16-bank groups are electrically separate nets, which is why the
same bus bit shows two very different slews.

**C3 — high-fanout control and data nets on standard cells.** `core.state[4]`,
`core.shamt[3:0]`, `apb_bridge.wdata_q[0]`, `axi_ic.txn_sel[0]`,
`apb_bridge.aw_ok` and similar nets drive 23–85 pins from a single `clkbuf_1`,
`mux2_1` or `nor*_1`. These are ordinary fanout violations and are closable by
fanout splitting: at 8 loads a `clkbuf_16` reaches 0.10 ns, far inside the
1.5 ns slew limit, and carries 0.055 pF, inside the 0.13–0.17 pF capacitance
limits.

**C4 — capacitance violations are a subset of C1–C3.** All 81 max-capacitance
violations sit on driver pins of the same nets (e.g. `clkbuf_1/X`, 0.56 pF
against a 0.13 pF limit). They are not a separate defect.

**C5 — the 0.04 ns macro limit is met only one pin per buffer.** The
probe measures the transition arriving at a macro `addr1` pin for seven driver
cells (five clock buffers, the strongest plain buffer and the strongest
inverter) and nine fanouts:

| Driver | 1 load | 2 | 4 | 6 | 8 | 12 | 16 | 24 | 32 |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| `clkbuf_1` | 0.12 | 0.23 | 0.44 | 0.65 | 0.86 | 1.28 | 1.70 | 2.54 | 3.38 |
| `clkbuf_2` | 0.07 | 0.11 | 0.21 | 0.31 | 0.40 | 0.60 | 0.80 | 1.19 | 1.58 |
| `clkbuf_4` | 0.05 | 0.08 | 0.13 | 0.18 | 0.23 | 0.34 | 0.44 | 0.65 | 0.87 |
| `clkbuf_8` | 0.04 | 0.06 | 0.09 | 0.12 | 0.14 | 0.20 | 0.26 | 0.38 | 0.50 |
| `clkbuf_16` | 0.04 | 0.05 | 0.07 | 0.08 | 0.10 | 0.14 | 0.17 | 0.24 | 0.31 |
| `buf_16` | **pass** | 0.05 | 0.07 | 0.08 | 0.10 | 0.14 | 0.17 | 0.25 | 0.32 |
| `inv_16` | **pass** | **pass** | 0.05 | 0.07 | 0.08 | 0.11 | 0.15 | 0.21 | 0.28 |

Every clock-buffer entry violates the 0.04 ns limit, at every fanout; the
`clkbuf_8`/`clkbuf_16` fanout-1 cases are 0.04 ns with slack −0.00. The two
general-purpose cells do no better than one pin per driver: `buf_16` passes only
at fanout 1 and `inv_16` only at fanout 1–2, and neither the 0.13 pF
capacitance limit on a single driver nor the address polarity makes an
inverter usable on these buses. So the limit is reachable only by giving every
one of the 1,760 macro pins its own `buf_16` — ≈1,760 extra cells (≈4 % of
44,766) with zero margin on a probe that already omits wire capacitance.
The limit is also inconsistent with its own library: the macro declares
`default_max_transition : 0.5` and gives `addr`/`wmask` buses a value **12.5×
tighter**, while the same macro's `din0` input has the same 6.89 fF pin
capacitance and no transition limit at all.

**C6 — the report under-counts.** The control experiment drives 32 `din0` pins
from a `clkbuf_1`; the transition measured **at the pin is 3.3764 ns** and
nothing is reported, although the library default is 0.5 ns. The same happens
in the real design: the 32 SRAM `din0` bit nets are 65-pin nets in this audit,
but they appear only through their `and2_1` driver (slew + capacitance rows on
the driver output) — **not one of their 2,048 macro pins is listed**. Therefore the
1,760 macro rows are the subset the model enforces (explicit bus limits), and
**3,083 is a floor, not a total**. `clkbuf_1` at 32 loads in the probe reports
3.38 ns, matching the 3.3764 ns control to two decimals, which cross-checks the
probe against the design flow.

## 5. Macro view and integration assumptions

Two facts matter for the physical flow, and one of them corrects the macro-view
inventory recorded in `physical/` (that directory is untracked, so the evidence
is repeated here rather than linked).

1. The netlist instantiates `sky130_sram_2kbyte_1rw1r_32x512_8` (64 banks for
   `sram_inst`, 16 for `tcm_inst`). The **exact** LEF, GDS, Liberty and Verilog
   model for that macro are present in the pinned PDK under
   `libs.ref/sky130_sram_macros/{lef,gds,lib,verilog}/` (LEF 26,311 B with pins
   `addr0[8:0]`, `addr1[8:0]`, `wmask0[3:0]`, `din0[31:0]`, `dout0/1[31:0]`;
   GDS 15.2 MB; Liberty 15,916 B). The earlier inventory searched `/d/tools` and
   missed the volare root, so its "no compatible views / pinout mismatch"
   conclusion applies only to the OpenROAD-flow-scripts `sky130ram` macros, not
   to the PDK macro the netlist actually uses. The PDK LEF pin names match the
   netlist port names exactly.
2. `physical/` still uses **placeholder abstracts** for `sram_inst`,
   `tcm_inst` and `rom_inst` (`MACRO_STRATEGY =
   TEMPORARY_PLACEHOLDERS_FOR_FROZEN_BLACKBOXES`), with no Liberty. A physical
   run on those views **cannot see any of the 1,760 macro-pin violations**: the
   pins that dominate this audit do not exist as timing/DRC objects there. That
   explains why placement reported `max_h = max_v = 0` congestion and a
   placement estimate (−286.34 ns) that is not comparable to the synthesis
   number.

Real macro area, for planning: 683.1 × 416.54 µm each ⇒ 0.2846 mm²; 80
instances ⇒ 22.8 mm², against the current 128 KiB placeholder (5427 × 4497 µm)
plus TCM placeholder (2406 × 2514 µm). Swapping the real views also shrinks the
die and therefore the wire load.

## 6. What this means for Phase 5

* The violations are **not an RTL defect** and do not justify another RTL
  timing change. They are (a) missing buffer insertion on 94 nets, and (b) a
  macro library limit that no cell in `sky130_fd_sc_hd` can meet.
* Buffer insertion fixes C1–C4 and would cut the reported count from 3,083 to
  roughly the 1,760 macro rows. Order-of-magnitude sizing from the probe, targeting
  ≤8 loads per driver: ≈100 buffers for the 9 `pc` bits, ≈230 for the 26
  standard-cell nets — a few hundred cells, <1 % of 44,766.
* It **cannot close C5** in any practical sense. One `buf_16` per macro pin
  would nominally reach 0.04 ns, but at zero margin on a model that already
  omits wire capacitance, for ≈1,760 extra cells. Closing the macro-pin rows
  needs one of: (a) a documented deviation backed by the macro's own
  characterisation at the actual input slew, (b) confirmation from the macro
  provider that 0.04 ns is a placeholder/typo for 0.4 ns, or (c) a different
  memory macro. Choosing between them is an engineering decision, not a flow
  setting, and is deliberately not taken here.
* Before any of that is measurable, the physical flow must read the real macro
  LEF and Liberty instead of placeholders.

## 7. Not claimed

* No placement, CTS, extraction or signoff: every number here is the same
  ideal-clock, no-SPEF model as RUN-0030.
* No buffer insertion was performed and no post-buffering count is claimed; the
  buffer sizing above is arithmetic from the probe, not a measured result.
* The probe's 0.04 ns "best case" has no wire load, so it is an upper bound on
  achievable quality, not an achievable result.
* 81 max-capacitance violations are reported by the same model; real
  capacitance after extraction will differ.
* The macro-limit discussion relies on the shipped Liberty; no silicon or
  Spice simulation of the macro input stage was run to challenge it.

## 8. Evidence

`research/runs/RUN-0031-drv-audit-2026-11-29/`

| Path | Contents |
|---|---|
| `README.md` | scope, method, commands, exit statuses |
| `manifest.json` | every file with size and sha256 |
| `commands.jsonl` | one record per command |
| `logs/design_rules.rpt.gz` | the audited report, copied from RUN-0030 (sha256 `8f521055…`) |
| `audit/audit_drvs.js` | netlist ↔ report join, bit-accurate fanout and driver attribution |
| `audit/audit.json` | 3,083 rows → 94 nets, with driver, fanout, load mix, limit, slew |
| `audit/summarize.js`, `audit/summary.json` | family tables used above |
| `probe/gen_slew_probe.js`, `drv_probe.v` | generated 63-net fanout sweep + `din0` control |
| `logs/probe_slew.tcl`, `logs/probe_slew.log` | OpenSTA probe run: violation table and the 3.3764 ns `din0` measurement |
