# Phase 5C — Physical Bottleneck Recovery (post-deadline)

Base: commit `d5b4245` (Phase 5B), preserved unmodified. Every number below was
produced by the scripts in `research/runs/RUN-0033-physical-bottleneck-2026-11-30/`
and is reproducible from the 5B databases (read-only) plus the new derived
artifacts. No RTL change, no timing exception, no PDK edit, no macro constraint
edit, no routing/SPEF/signoff claim.

## 1. Result summary

| track | question | measured outcome |
|---|---|---|
| A — macro locality | Why do 1,370 macro pins violate, worst 29.89 ns? | 100 % of `addr1` (720/720), 62 % of `addr0` (450/720) and 62 % of `wmask0` (200/320) fail; `din0`/`csb`/`web`/`clk` fail 0. Violating pins sit a median **3.15 mm** from their driver vs **1.14 mm** for clean pins (max 7.44 mm, r = 0.725). Load-end repeaters change nothing; a distributed chain with **≤1.27 mm** stages clears the pin. |
| B — placement runtime | Why does DPL stall 10–13 min? | It is fed the raw post-repair DB: **77,766 cells off-row and 54,723 inside macro rectangles** (vs 0/0 before repair), because `repair_design` parks its buffers at sink coordinates. Legalizer stuck at ~43.5 k illegal cells for 20 iterations, 2.1 GB RSS, one core. Global re-placement (63 s) then DPL **8 s** → legal. |
| C — CTS quality | Is −2.04 ns real or a modelling artifact? | Real but poor, not a modelling bug: network insertion delays **5.01–7.19 ns**, worst skew **2.10 ns**, 17-level trees, 3,233–5,556 µm average sink wire. Hold is clean (+0.11 ns). |
| D — PDN | Can `vccd1`/`vssd1` join the platform grid? | Naming resolved (**160/160** macro PG pins now on VDD/VSS, validated against LEF `USE POWER`/`USE GROUND`). Physical grid does **not** reach them: platform PDN is self-consistent but touches **0/80** macro PG rails. A naive met4 rail-strap attempt shorted VDD to VSS and was rejected. Macro power remains open, so routing was not attempted. |

New hard artifact: **a legal post-CTS database exists** (`physical/leg1/cts_legal.odb`,
124,184 instances, `check_placement` clean). 5B could not produce one.

## 2. Track A — macro locality

### 2.1 Distance is the dominant term

`physical/01_macro_locality.tcl` measures, for all 4,720 connected macro input
pins on the 5B post-repair DB, the Manhattan distance from the pin to the
instance that actually drives its net (`physical/loc1/macro_locality.csv`).

| class | pins | violating | distance all: median / p90 / max (µm) | distance violating: median / max (µm) |
|---|---|---|---|---|
| `addr1` | 720 | **720** | 3,417 / 5,540 / 7,437 | 3,417 / 7,438 |
| `addr0` | 720 | 450 | 1,581 / 4,290 / 5,696 | 2,817 / 5,696 |
| `wmask0` | 320 | 200 | 1,581 / 4,290 / 5,696 | 2,817 / 5,696 |
| `din0` | 2,560 | 0 | 1,581 / 4,290 / 5,696 | — |
| `csb0`,`csb1`,`web0` | 240 | 0 | ≤1,410 / ≤4,126 / ≤5,696 | — |
| `clk0`,`clk1` | 160 | 0 | 4,662–5,036 / ~7,000 / 8,286 | — |

All pins: median 2,017 µm, p90 4,727 µm, max 8,286 µm; **2,445 pins are
> 2,000 µm** from their driver. Joining measured slew to distance
(`audit/locality_join.js`, `physical/loc1/slew_vs_distance.json`):

| driver distance | pins | violating | rate |
|---|---|---|---|
| 0–500 µm | 1,049 | 46 | 4.4 % |
| 500–1,000 µm | 698 | 51 | 7.3 % |
| 1,000–2,000 µm | 528 | 205 | 38.8 % |
| 2,000–4,000 µm | 1,557 | 656 | 42.1 % |
| 4,000–9,000 µm | 888 | 412 | 46.4 % |

The worst pin is `sram_inst.g_bank[0].u_macro/addr1[8]`: **7,129 µm** Manhattan
(3,073 µm x + 4,056 µm y) from `fanout5098` (`buf_8`), slew 29.89 ns. Its
neighbours `g_bank[19]` (6,693 µm, 29.85 ns), `[28]` (6,256 µm, 29.73 ns) and
`[37]` (5,820 µm, 29.53 ns) fall off monotonically with distance — the 29.89 ns
is a wire-delay number, not a library artifact.

`din0` is the control that distance alone does not explain everything: those
pins are equally far but 100 % clean, because the resizer had already split each
bit's net differently. What separates them is the *last-hop* structure, which
the two experiments below isolate.

### 2.2 Experiment 1 — load-end repeaters (rejected as a fix)

`physical/02_local_repeaters.tcl` inserts one `buf_8` immediately before each of
the 1,370 violating pins and places it in the routing channel 8 µm below the
macro (`local_repeaters.csv`, 1,370 buffers, mean pin distance ≈ 10 µm):

| metric | before | after |
|---|---|---|
| WNS | −15.57 ns | −15.57 ns |
| TNS | −11,437.44 ns | −11,437.43 ns |
| design area | 23,971,059 µm² | 23,991,628 µm² |

Nothing moved. A repeater at the sink cannot repair the metres-long wire that
feeds it: the pin now inherits the repeater's input slew, which is the same
long-wire slew. This is the measured falsification of "buffer at the macro pin".

### 2.3 Experiment 2 — distributed repeater chain (the fix that works)

`physical/03_repeater_chain.tcl` rebuilds four worst pins (each ~4.7–5.1 mm
Euclidean from its driver) as private chains of K = 4/8/16/32 `buf_8` stages,
evenly spaced along the driver→pin line. One `report_check_types` table is
emitted after each chain, so slew is attributable to K
(`audit/chain_results.js`, `physical/chain1/chain_results.json`):

| pin | baseline slew | K | stage length | after |
|---|---|---|---|---|
| `g_bank[0]/addr1[8]` | 29.89 ns | 4 | 1,272 µm | **clean (≤0.50 ns)** |
| `g_bank[0]/addr1[7]` | 29.84 ns | 8 | 634 µm | clean |
| `g_bank[19]/addr1[8]` | 29.85 ns | 16 | 297 µm | clean |
| `g_bank[19]/addr1[7]` | 29.80 ns | 32 | 148 µm | clean |

The total violating-row count stays at ~1,418 because each chain's *first*
repeater input becomes a standard-cell slew violation (1,418 → 1,419): the
source-side net still has the bad slew. So the requirement is not "add buffers"
and not "buffer at the load", but **re-drive the bus with a repeater tree whose
stages are ≤1.27 mm, starting at the source**. For a 7.1 mm path that is ~6
stages; a 10-column × 8-row bank band needs roughly one column driver plus row
drivers per bit.

## 3. Track B — detailed-placement runtime

### 3.1 The input DB is the problem

`audit/row_capacity.js` on the 5B artifacts (`physical/row_capacity_*.json`):

| DEF | cells | off any row origin | inside a macro rectangle |
|---|---|---|---|
| `placed.def` (pre-repair) | 44,660 | 0 | 0 |
| `repaired.def` (post-`repair_design`) | 122,448 | **77,766** | **54,723** |
| `cts_unlegalized.def` (5B) | 124,303 | — | — (inherits the above) |

`repair_design` inserts buffers and parks them at their sink coordinates; the
sink of an address bit is a macro pin *inside* the macro footprint, and ~10
resizer stages stack per pin. Exact-coordinate stacking is not the issue (only
132 instances share a site, max stack 2) — illegality and blockage are.

### 3.2 Instrumented reproduction

`physical/04_dpl_diagnose.tcl` + `scripts/run_dpl_diag.sh` reproduce the stall
with the DB on ext4 (read_db 14.2 s from `/mnt/d` vs 2.3 s from `/tmp`), stdout
unbuffered, RSS sampled every 10 s (`logs/dpl_repaired.log`, `_rss.log`):

```
Iteration | Total Violations | Illegal Cells | Illegal Sites
        0 |           679522 |         51056 |        388515
       10 |           519539 |         43471 |        331700
       20 |           493508 |         43520 |        322145
```

Illegal cells never fall below ~43.5 k, RSS is flat at 2.12 GB, one core at
100 %, and the run was stopped after ~5 min (5B had already burned 13 + 11 min).
This is not a hang and not CTS-specific: the pre-CTS DB alone reproduces the
same `DPL-0033` signature (129 off-row, 419 overlaps, 77,788 site-alignment
failures) as the 5B post-CTS attempt.

### 3.3 Fix and reproducible strategy

`physical/04b_replace_after_repair.tcl` (`scripts/run_replace.sh`) re-runs
`global_placement -density 0.30` over the repaired DB (macros are `FIRM`, so the
floorplan is preserved), then DPL:

| step | time | result |
|---|---|---|
| global placement | 63 s | buffers pulled out of macros |
| detailed placement | **8.3 s** | legal, `check_placement` clean |
| timing | — | WNS **−25.34 ns**, TNS −22,383 ns, 10,497 violation rows |

The 5B post-repair buffer gain does not survive honest legalization: the
resizer's apparent −15.57 ns depended on its buffers sitting on top of the macro
pins. Reproducible rule for this design: **never hand DPL a resizer output that
was never globally re-placed; run GP + DPL after any `repair_design`**.

### 3.4 Legal CTS (the stage 5B could not reach)

`physical/07_cts_on_legal.tcl` runs CTS on the legal post-repair DB and then
legalizes again:

| step | time | result |
|---|---|---|
| CTS + `repair_clock_nets` | 8 s | 5B options, skew −2.37 ns (pre-legalize) |
| detailed placement | 9.9 s | `check_placement` clean |
| independent re-read (`08_sta_legal_cts.tcl`) | — | 124,184 instances, legal, WNS **−25.02 ns**, TNS −21,833 ns, hold **+0.12 ns**, 10,500 violation rows |

Artifacts: `physical/leg1/cts_legal.{def,odb}` (ODB ~68 MB, local only).
`report_clock_skew` SIGSEGVs on this post-legalize DB in this OpenROAD build
(`Signal 11` after the latency header) — a report-only crash, documented; the
skew number above is from before legalization.

## 4. Track C — CTS quality

`physical/05_cts_analyze.tcl` (`logs/cts_analysis.log`) on the 5B post-CTS DB:

* 4 clock roots: `clk`, `clk_regs`, `apb_bridge.clk`, `apb_bridge.clk_regs`;
  CTS created 125 + 1,377 buffers, max depth 17.
* Sinks: 3,514 register `CLK` pins, 80 macro `clk0`, 80 macro `clk1`.
* Average sink wire length: **5,555.79 µm** for the 160 macro clock sinks,
  **3,233.20 µm** for the 3,592 register sinks.
* Insertion delay range **5.01 → 7.19 ns**; worst skew **2.10 ns** (fall→fall);
  5B setup skew −2.04 ns, 5C legal-tree pre-legalize skew −2.37 ns.
* Hold worst slack **+0.11 ns** (5B DB) / **+0.12 ns** (legal DB) — no hold
  violations.

Verdict: **valid but poor**. The −2.04 ns is not a sign or modelling artifact:
`report_clock_skew` prints the target latency as a negative *contribution*
(source 5.05 ns, target 7.19 ns), and `report_clock_latency` independently shows
a 5.85 vs 7.19 ns spread. The tree is 17 deep because 3,592 sinks are spread
over a 6.8 × 3.5 mm macro band; skew is a consequence of placement and sink
distribution, not of a wrong clock definition.

## 5. Track D — macro PDN integration

### 5.1 Naming mismatch is resolved (logical)

Platform `pdn.tcl` declares VDD/VSS with pin patterns `VDD/VDDPE/VDDCE/VPWR/VPB`
and `VSS/VSSE/VGND/VNB`. The macro has `vccd1` (`USE POWER`, met4 rails at local
x 4.76–6.50 and 676.60–678.34, y 4.76–411.78) and `vssd1` (`USE GROUND`, met4
rails at x 1.36–3.10 and 680.00–681.74, plus met3 rails). `06_pdn.tcl` adds:

```tcl
add_global_connection -net {VDD} -inst_pattern {.*} -pin_pattern {^vccd1$} -power
add_global_connection -net {VSS} -inst_pattern {.*} -pin_pattern {^vssd1$} -ground
```

Measured: **160/160** macro PG iterms connected to a net (2 per macro). This is
a declaration validated against the LEF attributes — no rename, no invented pin.

### 5.2 Geometry is not resolved (physical)

Two pdngen runs, both verified independently from the written DEF by
`audit/pdn_macro_overlap.js` (it intersects real DEF special-net shapes with the
LEF pin rectangles):

| run | pdngen | `check_power_grid` | macros with any PG rail touched |
|---|---|---|---|
| `pdn0` platform-only | OK (49.5 s) | PSM-0040 all VDD/VSS shapes connected | **0 / 80** |
| `pdn1` + met4 rail straps | met4 VDD↔VSS **shorts** (PSM-0043, message limit hit) | **PSM-0069 failed on VDD and VSS** | 0 / 80 |

The platform grid is internally consistent but its macro grid is a boundary ring
that never overlaps the inner rail rectangles. The rail-strap attempt is
rejected: macro-grid stripe offsets are interpreted in die coordinates, not
macro-local ones, so the straps landed at x ≈ 7,108 µm instead of each macro's
rails and collided with the boundary ring on the same met4 layer.

**Consequence:** the macros have no physical power connection. Routing, IR drop,
SPEF and DRC/LVS are therefore not attempted — and must not be until the macro
grid is solved. The concrete next step is a per-macro grid (`-instances` with
`-cells` per macro) whose two met4 straps are placed at that macro's absolute
rail x, with the straps' net assignment matching the core met4/met5 grid, or an
explicit via plan from the met4 rails to core met5.

## 6. What is claimed, and what is not

Claimed (measured): macro-pin failure attribution and its distance law;
falsification of load-end buffering; a working distributed-repeater spacing
(≤1.27 mm); DPL stall root cause and a 71 s legalization strategy; a legal
post-CTS database; CTS latency/skew/topology figures; the PDN naming fix and the
proof that the physical macro grid does not reach the pins.

Not claimed: timing closure, routing, PDN completion, IR, SPEF, DRC/LVS,
signoff, tapeout. Placement parasitics are estimates; the legal CTS DB has WNS
−25.02 ns and is not a good placement, only a legal one.

## 7. Next steps (in order)

1. Build the per-macro PDN grid at absolute rail coordinates; accept only a run
   where `pdn_macro_overlap.js` reports 80/80 macros with both nets and
   `check_power_grid` passes, then re-run on the legal CTS DB.
2. Replace load-end resizer buffers with a source-rooted repeater tree: column
   drivers (10) plus row drivers (8) per bus bit, ≤1.27 mm stages; measure the
   same tables.
3. Re-floorplan so the address source sits inside the bank band (halves the
   worst source distance) before attempting routing.
4. Only after 1–3: `global_route`, then SPEF, then signoff stages.

---

# Phase 5D addendum — macro PDN closed, split-band locality rejected

Date: 2026-11-30. Run bundle: `research/runs/RUN-0034-pdn-locality-2026-11-30`.
Baseline commit `8f62588`; RUN-0032 and RUN-0033 untouched.

## 8. Macro PDN closure (achieved)

Root cause of the 5C PDN failure was confirmed by geometry: RUN-0033 `pdn1`
assigned VDD to the macro's `vssd1` rail column (x local 680.87) and VSS to
343.25, then arrayed `via5_6_*` every 27.2 µm, landing in opposite-net met5
stripes (PSM-0043, PSM-0069). The macro met4 rail pitch is not commensurate with
the core met4 pitch, so no grid offset avoids the collision.

Further measurements changed the construction: the core met4 grid is **clipped
around macros** (only short segments in the 20 µm channels), so a met4 strap
cannot reach it inside the band and any met4 strap collides with opposite-net
segments there. met5, however, is continuous across the band and is tied to the
core grid outside it.

Final construction (`scripts/inject_macro_pdn.js`): one `M4M5_PR` via at every
crossing of a macro met4 rail with a **same-net** met5 stripe (VDD y = 38.08 +
27.2k, VSS y = 24.48 + 27.2k), inserted into the existing special-net routing.
No new straps, no net-blind via arrays. Platform `DRCFILL` (364,006 shapes) is
removed because density fill is not connectivity and can short added geometry.

Measured results:

| Check | Result |
|---|---|
| Macro PG iterms on a net (DEF netlist) | 160 / 160 |
| Macros with VDD and VSS (independent geometry verifier) | 80 / 80, 80 / 80 |
| Added `M4M5_PR` vias | 2,440 (min 15 per macro per net) |
| Opposite-net contacts (verifier) | 0 |
| OpenROAD `check_power_grid` | VDD and VSS pass (PSM-0040) |

Artifacts: `physical/pdn1/pdn_macro.def`, `pdn_macro.odb`,
`audit/pdn_verify.json`, `logs/pdn_check.log`.

## 9. Split-band locality experiment (rejected)

Transform: four macro rows bottom, four top, contiguous 1,308 µm standard-cell
band in the middle, same die and netlist. The full flow failed structurally
(GP1 498 s, DPL padding violations, repair WNS −214.32 ns, follow-up GP at 237%
utilization). A place-only variant completed and measured:

| Metric | 5B baseline (repaired DB) | Split-band |
|---|---|---|
| Median driver→pin distance | 2,017 µm | 4,750 µm |
| p95 | 5,259 µm | 8,856 µm |
| Max | 8,285 µm | 11,669 µm |
| WNS (placement parasitics) | — | −7,104.69 ns |

The split-band floorplan doubles median locality and collapses timing with this
placer; it is rejected, and the baseline floorplan remains the reference.

## 10. Updated claims and next steps

Now claimed: macro PDN connectivity, 160/160 terminals, no shorts, independently
verified, plus a negative locality result with measurements.

Still not claimed: routing, SPEF, DRC/LVS, IR, timing closure, signoff.

Next: (1) regenerate density fill after routing; (2) re-run PDN on the legal CTS
DB; (3) attack timing with a source-rooted repeater tree rather than floorplan
moves; (4) only then `global_route` and extraction.
