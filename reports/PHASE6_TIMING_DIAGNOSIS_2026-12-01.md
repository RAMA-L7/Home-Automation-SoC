# Phase 6 — Physical Timing Diagnosis and One Targeted Repair

Date: 2026-12-01
Baseline: `b04a700`. Evidence bundle: `research/runs/RUN-0035-phase6-timing-2026-12-01/`.
Input: RUN-0033 legal post-CTS database (WNS −25.02 ns, TNS −21,833 ns).

## Why the objective changed

Phases 5A–5D made the flow real (real macros, real placement, legal CTS, closed
macro PDN, reproducible evidence). Continuing to move floorplan geometry without
a measured target would have produced more runs, not more design. Phase 6 used
the existing physical artifacts to identify the actual critical paths and made
one change against them.

## Workstream 1 — the −25 ns is one cone, not macro locality

Every violating endpoint was extracted and classified (1,541 endpoints,
`audit/paths_all_end.rpt`, `classify_endpoints.js`):

| class | endpoints | TNS | share |
|---|---:|---:|---:|
| flop → flop (core logic) | 1,457 | −21,677 ns | **99.3 %** |
| macro `addr0` stdin | 84 | −157 ns | 0.7 % |
| any other macro pin | 0 | 0 | 0 % |

There are only **24 distinct startpoints**. One of them, `_57006_/Q`, launches
**1,366** of the 1,541 violating endpoints: **97.4 % of TNS**. The 400 worst
paths share a 109-pin common prefix and then fan out to 400 different registers.

Hypotheses resolved by measurement:

| hypothesis | verdict |
|---|---|
| long macro-to-core paths / macro address distribution | **no** — all macro endpoints = 0.7 % TNS, worst −2.86 ns |
| clock insertion and skew | **skew no** (median 0.04 ns); insertion is 6.04 ns of latency, not setup |
| excessive buffer stages | **partly** — 16 buffers add 9.07 ns, but buffer delay halved when re-run (§3) |
| logic depth | **yes, at the edge** — 73–77 stages; ideal-wire WNS for the same netlist is +1.83 ns (RUN-0030) |
| high-capacitance interconnect / slew | **yes, dominant** — 98 % of delay is cell delay, inflated by 1–3 ns input slews; source net is 264 fF over 1.1 mm |
| missing routed parasitics | unknown by construction — all timing is placement-estimated |

## Workstream 2 — architecture options, before implementing anything

Measured on the macro pin table (`audit/macro_arch.js`, 4,720 pins / 1,083 nets):

- **bank-local decoding already exists**: each `csb0/1` is a separate net with
  fanout 1 and a driver ≤745 µm away. There is no central bank decoder to fix.
- **address distribution** is the only macro-wide broadcast: 18 `addr1` nets
  with 35–45 loads each over 3.4 mm median (7.4 mm max), plus 162 `addr0` and
  643 `din0` nets with up to 50 loads.
- **source-side replication / fanout segmentation** would shorten those nets.
  It is feasible without a functional change, but it targets a class worth 0.7 %
  of TNS; its measured symptom is `max_slew` (43.74 ns), which the repair pass
  fixed directly.
- **registered address distribution** would add a cycle before the macro and
  change the SRAM read/write timing contract — an RTL/spec change, not a
  physical optimization, and it was not made.
- **clock broadcast** is one net per port feeding 80 macros across 5–8.3 mm;
  it explains the 6.04 ns insertion delay with only 0.04 ns skew.

No speculative architectural change was implemented.

## Workstream 3 — one controlled experiment

Single change: one `repair_design` pass on the untouched legal post-CTS
database. Same libraries, SDC, wire RC and placement parasitics as the baseline.
No RTL, floorplan, macro or constraint change.

| metric | before | after |
|---|---:|---:|
| WNS | −25.02 ns | **−13.84 ns** |
| TNS | −21,833.27 ns | **−12,289.88 ns** |
| worst macro-input slew | 43.74 ns | **0.69 ns** |
| area | 23,992,236 µm² | 24,307,630 µm² (+1.31 %) |
| instances | 124,184 | 150,799 |
| resizer actions | — | 762 resized, 26,615 buffers on 5,128 nets |

Legality: the legalizer needed three passes (18 → 1 → 0 overlapping pairs) and
finished with `check_placement` clean. The artifact is
`RUN-0035/physical/rep3/repaired_legal2.odb`.

The same cone still dominates after the repair (82 stages, 32.4 ns cell delay,
1.46 ns max slew): slew amplification was removed, logic depth was not.

## Workstream 4 — the next physical stage is a flow-order fix

Prerequisites for routing are a legal **and** PDN-complete database. None
exists: the legal databases (baseline and repaired) were placed before any PDN,
and the only PDN-complete database (RUN-0034 `pdn1`) has no standard cells.

Tested rather than assumed: running the verified RUN-0034 platform PDN on the
repaired placed database connects 160/160 macro PG terminals but produces
**431 shorted shapes against 123 cell instances** (met1–met5) and fails
`check_power_grid` on both nets. The artifact is rejected.

Therefore routing was **not** attempted. The router script
(`physical/04_route_prereq.tcl`) exists and is gated on that prerequisite.

## Recommendation for Phase 7

1. **PDN-first rebuild**: place on RUN-0034 `pdn1` (floorplan + verified macro
   PDN) → DPL → CTS → `repair_design` with post-placement parasitics → DPL.
   This run shows the repair pass alone is worth 11.2 ns of WNS; doing it in the
   right order makes the result routable.
2. **Then** attempt `global_route` with a congestion report, and only claim
   routing after detailed route and DRC.
3. **Then** attack what remains: the 82-stage `_57006_` cone. The measured
   levers, in order of size, are stage count (PC/branch adder and control decode
   inside the cone) and drive strength. The RUN-0030 Kogge-Stone change shows
   the method: one RTL structural change, verified functionally (47/47 ISA,
   52/52 ALU), synthesized and measured on the same constraints.

## What is not claimed

No routed, extracted, SPEF, DRC/LVS, IR-drop or signoff result. Timing is
placement-parasitic estimation, before and after, and is comparable only within
that model. The repair is logically neutral by construction but no formal
equivalence proof was run. The netlist, RTL, SDC, Liberty, PDK and floorplan are
unchanged.
