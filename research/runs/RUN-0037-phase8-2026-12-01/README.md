# RUN-0037 — Phase 8: Global routing congestion recovery (one controlled intervention)

Date: 2026-12-01
Baseline commit: `dc910d6` (Phase 7). Preserved read-only: RUN-0032 through
RUN-0036 evidence, RUN-0035 rejected PDN overlay, RUN-0036 rejected `p2`/`rep1`.
Inputs are read-only: RUN-0036 `p2b/repaired_placed.odb` (pre-CTS, 122,471
instances, legal, PDN-connected) and `rep2/postrep_legal.odb` (post-CTS
checkpoint, 150,875 instances, legal, PDN-connected). No RTL, SDC, timing
exception, Liberty, PDK, macro definition, floorplan or macro placement change.
No RTL integration, no DRC/LVS/IR/signoff claim.

## Question

Phase 7 left one measured blocker: global route does not converge — 155,535
nets at 28.47 % average usage, residual congestion 1,057,399, concentrated on
met2/met4. Phase 8 had to determine whether that overflow is recoverable by a
single, evidence-backed physical intervention, and to produce a zero-overflow
global route if feasible.

## Answer in one paragraph

**No — the overflow is not recoverable by a placement-only intervention, and the
one intervention attempted made it worse.** Diagnosis first: the macro band
(y < 3,572.32 µm) is 92.70 % macro by area with only 20.00 µm free channels in
both directions, and **58,137 of 150,875 standard cells (38.5 %) sit inside that
band** (in the channels), competing with the 7,823 nets that reach the macros'
met4 bottom-edge pins. The overflow is diffuse (top-100 100 µm bins carry only
~1.5 % of the sample mass) and 95.1 % of the 20,000 sampled markers fall inside
macro bboxes; 83.2 % of the named overflowing nets do not touch a macro pin, so
the congestion is cell-to-cell traffic trapped in the channels, not a few macro
nets. The intervention — a **hard placement blockage over the band, then re-place**
from `p2b` — empties the band (0 cells in band, legal, PG clean) but the
post-CTS repair pass then inserts **77,912 buffers (3.0× the 26,476 of the
baseline)** because every macro-adjacent net gets longer, and the detailed
placement of the resulting 201,931 instances **did not converge in 35+ minutes**
and was killed. Measured on the pre-CTS stage where the intervention is
actually legal, global route residual went from **894,290 (baseline placement)
to 1,037,403 (blocked placement), +16.0 %**, with met4 overflow rising from
349,764 to 505,584 and top-10-bin concentration from 1.55 % to 5.43 %.
The intervention backfires: moving cells out of the band forces every macro net
to run the full macro height on met4, concentrating demand on the one layer the
macro pins live on. **Highest verified physical stage for RUN-0037: pre-CTS
global route, which fails with 1,037,403 residual.** The post-CTS checkpoint
remains RUN-0036 `rep2` (1,057,399 residual, the comparison baseline). No
zero-overflow route was produced.

## What changed vs Phase 7

- One physical change only: a placement blockage over the macro band
  (0,0)–(7300, 3572.32) µm, applied before global placement. No other
  variable moved (same netlist, SDC, libraries, macro positions, PDN,
  global-placement density 0.30, pads, CTS options, repair options, route
  settings `congestion_iterations 10`, `set_routing_layers -signal met1-met5
  -clock met3-met5`).
- No RTL, SDC, timing exception, Liberty, PDK, or macro definition touched.

## Evidence layout

- `physical/10_blocked_place.tcl` + `logs/10_blocked_place.log` — intervention
  placement (0 cells in band, legal, PG clean).
- `physical/14_cts_on_pdn_blocked.tcl` + `logs/14_cts.log` — CTS on the blocked
  placement (legal, PG clean, WNS −24.53).
- `physical/15_postcts_repair_legal_blocked.tcl` + `logs/15_repair.log` +
  `logs/15_repair_REJECTED_no_legalization.log` — repair inserted 77,912
  buffers; detailed placement did not converge in 35+ min (killed); rejected.
- `physical/16_route_prereq_blocked.tcl` + `logs/16_route_B_blocked.log` —
  experiment global route, residual 1,037,403 (FAIL).
- `physical/16_route_A_baseline.tcl` + `logs/16_route_A_baseline.log` —
  like-for-like pre-CTS baseline route, residual 894,290 (FAIL).
- `audit/parse_congestion.js` + `audit/*_spatial.json`, `*_ascii.txt`,
  `*_bins100.csv` — marker spatial analysis for the RUN-0036 baseline report,
  grtA and grtB.
- `audit/macro_lef_probe.sh`, `audit/lef_dump.sh` — macro LEF facts.
- `audit/macro_nets.csv` (7,823 macro nets), `audit/marker_nets.csv`.
- `audit/cell_y_hist.txt` — corrected band cell histogram.

## Conclusion

The congestion is a floorplan problem, not a placement problem that can be fixed
by emptying the channels: the channels are the only place cells can sit near
macro pins, and emptying them pushes macro nets onto met4 across the full macro
height, which is worse. The recommended next phase is a **floorplan revision**
(wider channels between macro rows, or macro pins brought to the top/bottom
edges, or fewer/shorter macro rows) — which is outside the "no floorplan or
macro change" constraint of this phase and requires its own timing/legality
re-validation. No detailed routing, extracted timing, DRC, LVS, IR-drop or
signoff claim is made.
