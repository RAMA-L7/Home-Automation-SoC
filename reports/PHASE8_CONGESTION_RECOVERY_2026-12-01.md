# Phase 8 — Global Routing Congestion Recovery

Date: 2026-12-01
Baseline: `dc910d6` (Phase 7). Evidence bundle:
`research/runs/RUN-0037-phase8-2026-12-01/`.

## 1. Result in one line

**No zero-overflow route was produced.** One controlled intervention (a hard
placement blockage over the macro band) was executed end to end; it empties the
band of cells but worsens global-route residual congestion by 16.0 % (894,290 →
1,037,403) and breaks the post-CTS repair/legalization step. Highest verified
physical stage for RUN-0037: **pre-CTS global route, FAIL, 1,037,403 residual.**
The post-CTS checkpoint remains RUN-0036 `rep2` (1,057,399 residual).

## 2. Diagnosis (measured, not asserted)

Source: `audit/parse_congestion.js` over RUN-0036 `physical/grt/congestion.rpt`
(20,000 sampled markers; the report is capped at 20,000 of 1,057,399 overflow
units and prints `on Layer -`, so layer attribution also uses the route log).

- 95.1 % of sampled marker congestion units fall inside macro bboxes
  (30,404 of 31,982); only 4.9 % in the 20 µm channels; 7 units above the band.
- Marker y-histogram is confined to y ≤ ~3,500 µm (the macro band):
  1,434 / 3,144 / 4,082 / 2,997 / 2,597 / 2,268 / 3,229 / 249 across
  500 µm bins.
- Vertical-dominant: 20,244 vertical vs 11,738 horizontal markers.
- Diffuse, not a few hot cells: top-100 100 µm bins carry ~1.5 % of the sample;
  2,408 of 3,650 possible macro bins occupied.
- 6,607 distinct nets named in markers; top-1,000 carry 43.5 %.
- Only 16.8 % of markers (3,360) touch a macro pin; 83.2 % (16,640) do not —
  the overflow is cell-to-cell traffic trapped in the channels.
- Floorplan: 80 macros, all `R0`, x 100–7,111 µm, y 100–3,572.32 µm;
  92.70 % macro coverage of the band; 20.00 µm free channels both directions.
- **58,137 of 150,875 standard cells (38.5 %) are placed inside the band**
  (in the channels).
- Macro LEF: all signal pins on met4, on the macro's bottom edge
  (e.g. `din0[0] RECT 115.6 0.0 115.98 1.06`); layer histogram of RECT/LAYER
  lines met1 1, met2 1, met3 21, met4 112. 9,840 signal pins, 7,823 macro nets.
- Design area 24,311,117 µm² includes 22.7 M µm² of macro area; real
  standard-cell footprint ≈ 1.55 mm².

Conclusion of the diagnosis: the channels are the only legal area next to macro
pins, 38.5 % of cells fit there because macro area is 22.76 of 24.55 mm², and
the overflow is diffuse cell-to-cell traffic on met1/met2/met3/met4 in those
channels — not a few macro nets that could be re-routed.

## 3. The intervention (one variable)

Hard placement blockage over the macro band (0,0)–(7,300, 3,572.32) µm,
applied before global placement, then re-place from RUN-0036 `p2b`. Nothing else
changed: same netlist, SDC, libraries, macro positions, PDN, global-placement
density 0.30, pads, CTS options, repair options, and route settings
(`congestion_iterations 10`, `set_routing_layers -signal met1-met5 -clock met3-met5`).

Measured placement result: 0 cells in band, legal, PG clean
(`logs/10_blocked_place.log`: WNS −24.77 / TNS −23,238, vs −19.21 / −17,539 at
`p2b`).

## 4. What broke

Post-CTS repair inserted **77,912 buffers (3.0× the 26,476 of the baseline)**
because every macro-adjacent net gets longer when cells can no longer sit in the
channels. Detailed placement of the resulting 201,931 instances did not converge
in 35+ minutes at 100 % CPU and was killed (`logs/15_repair_REJECTED_no_legalization.log`).
Cause: the blockage forces every macro-adjacent net long, the resizer
over-buffers, and the placer cannot legalize the larger cell set in the reduced
legal region.

## 5. Before / after global route (pre-CTS, like-for-like)

| metric | baseline `grtA` | experiment `grtB` | Δ |
|---|---:|---:|---:|
| instances | 122,471 | 122,471 | 0 |
| nets | 127,941 | 127,941 | 0 |
| total wirelength (µm) | 29,030,459 | 35,270,226 | +21.5 % |
| residual congestion | 894,290 | 1,037,403 | +16.0 % |
| met1 congestion | 97,469 | 9,870 | −90 % |
| met2 congestion | 410,811 | 518,554 | +26 % |
| met3 congestion | 24,114 | 2,961 | −88 % |
| met4 congestion | 349,764 | 505,584 | +45 % |
| met5 congestion | 12,132 | 434 | −96 % |
| top-10-bin concentration | 1.55 % | 5.43 % | +3.5× |
| result | FAIL (GRT-0116) | FAIL (GRT-0116) | both fail |

The experiment's ASCII map (`audit/grtB_ascii.txt`) shows the overflow
concentrated into a few hot bins on the right edge (x ≈ 6,900–7,000 µm,
y ≈ 1,300–2,300 µm) at up to 274 units/bin, vs the baseline's diffuse
pattern. That is the signature of all macro nets being forced to run the full
macro height on met4 to reach cells now confined above the band.

## 6. Comparison against the Phase 7 post-CTS baseline

| metric | RUN-0036 `rep2` (post-CTS) | RUN-0037 experiment (pre-CTS) |
|---|---:|---:|
| residual congestion | 1,057,399 | 1,037,403 |
| instances | 150,875 | 122,471 |
| WNS (placement parasitic) | −15.13 ns | −24.77 ns (pre-repair) |

The experiment does not beat the post-CTS baseline on congestion and is far
worse on timing/area. The post-CTS checkpoint remains the best verified state.

## 7. Rejected attempts (preserved)

1. `e1rep` post-CTS repair + DPL (`logs/15_repair_REJECTED_no_legalization.log`):
   repair inserted 77,912 buffers; detailed placement of 201,931 instances did
   not converge in 35+ min at 100 % CPU and was killed. Rejected; preserved.
2. Keeping cells in the band is the baseline; emptying it is the tested and
   rejected intervention.

## 8. Conclusion and recommendation

- The 58,137 in-band cells are a symptom of the floorplan, not a removable
  cause: the 20 µm channels are the only legal area next to macro pins, and
  38.5 % of the cell count fits there because macro area is 22.76 of 24.55 mm².
- Emptying the channels does not reduce overflow; it raises it 16 % and
  concentrates it on met4, because macro pins are on met4 bottom edges and every
  macro net must now traverse the full macro height on met4.
- No placement-only intervention available under the phase constraints (no
  floorplan/macro/RTL/SDC/PDK change) achieves zero overflow.
- Highest verified physical stage for RUN-0037: pre-CTS global route, FAIL,
  1,037,403 residual. No detailed routing, extracted timing, DRC, LVS, IR-drop
  or signoff claim is made.
- Recommended next phase: **floorplan revision** (wider inter-macro channels,
  macro pins on top/bottom edges, or shorter macro rows), with full legality,
  PDN, CTS and timing re-validation. This is outside this phase's constraints
  and needs its own phase.

Evidence: `research/runs/RUN-0037-phase8-2026-12-01/` (README, RESULTS,
manifest, commands, logs, audit).
