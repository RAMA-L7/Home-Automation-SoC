# RUN-0037 — Measured Results

Baseline commit `dc910d6` (Phase 7). Inputs read-only: RUN-0036 `p2b` (pre-CTS)
and `rep2` (post-CTS). All timing uses `estimate_parasitics -placement` with
`sky130hd/setRC.tcl`, `clk` 20 ns. Coordinates are DEF microns.

## 1. Diagnosis — where the 1,057,399 overflow comes from

Source: `audit/parse_congestion.js` over RUN-0036 `physical/grt/congestion.rpt`
(20,000 sampled markers; report capped at 20,000 of 1,057,399 overflow units and
prints `on Layer -`, so layer attribution also uses the route log totals).

| marker statistic | value |
|---|---:|
| sampled markers | 20,000 |
| congestion units in sample | 31,982 |
| markers with y in 0–500 µm | 1,434 |
| 500–1,000 | 3,144 |
| 1,000–1,500 | 4,082 |
| 1,500–2,000 | 2,997 |
| 2,000–2,500 | 2,597 |
| 2,500–3,000 | 2,268 |
| 3,000–3,500 | 3,229 |
| 3,500–4,000 | 249 |
| markers inside macro bboxes | 30,404 units (95.1 %) |
| markers in macro-band gaps | 1,571 units (4.9 %) |
| markers above the band | 7 units |
| horizontal / vertical markers | 11,738 / 20,244 |
| top-100 bins share of sample | ~1.5 % (diffuse, not a few hot cells) |
| distinct nets named in markers | 6,607 |
| top-1,000 nets share of marker mass | 43.5 % |
| markers whose net touches a macro pin | 3,360 (16.8 %) |
| markers whose net does NOT touch a macro | 16,640 (83.2 %) |

Floorplan / macro facts (`audit/03_floorplan_truth.tcl`, `audit/macro_lef_probe.sh`):

| fact | value |
|---|---:|
| macros | 80, all `R0`, x 100–7,111 µm, y 100–3,572.32 µm |
| macro band coverage | 92.70 % |
| free channel width (both directions) | 20.00 µm |
| standard cells in band (y < 3,572.32 µm) | **58,137 of 150,875 (38.5 %)** |
| macro area | 22.76 mm² of 24.55 mm² band |
| macro LEF signal pins | met4 only, all on the macro's bottom edge (e.g. `din0[0] RECT 115.6 0.0 115.98 1.06`) |
| macro LEF layer histogram (RECT/LAYER lines) | met1 1, met2 1, met3 21, met4 112 |
| macro signal pins total | 9,840 |
| macro nets (nets touching a macro pin) | 7,823 |
| clock nets | 1,651 |
| GRT blockages | 70,455 |
| design area (report_design_area) | 24,311,117 µm² (includes 22.7 M µm² macro area) |
| real standard-cell footprint | ≈ 1.55 mm² |

Per-layer route totals (RUN-0036 `rep2` route, from `logs/06_route.log`):

| layer | resource | demand | usage | total congestion |
|---|---:|---:|---:|---:|
| met1 | 4,722,022 | 1,422,? | 30.1 % | 122,962 |
| met2 | 3,587,825 | — | 17.5 % | 627,654 |
| met3 | 2,729,962 | — | 21.9 % | 21,453 |
| met4 | 1,800,160 | — | 39.8 % | 269,848 |
| met5 | 385,038 | — | 15.6 % | 15,482 |
| **total** | **13,224,?** | — | **28.47 %** | **1,057,399** |

## 2. The intervention and its measured effect

Intervention (one variable): hard placement blockage over the macro band
(0,0)–(7,300, 3,572.32) µm, then re-place from `p2b`. Everything else
identical to RUN-0036 (netlist, SDC, libraries, macro positions, PDN, density
0.30, pads, CTS options, repair options, route settings).

| stage | tag | instances | area (µm²) | WNS (ns) | TNS (ns) | placement | PG |
|---|---|---:|---:|---:|---:|---|---|
| baseline pre-CTS input | `p2b` | 122,471 | 23,970,691 | −19.21 | −17,539 | legal | PASS |
| blocked placement | `e1` | 122,471 | 23,970,691 | −24.77 | −23,238 | **legal** | **PASS** |
| CTS on blocked placement | `e1cts` | 124,019 | — | −24.53 | −24,430 | legal | PASS |
| post-CTS repair (buffers) | `e1rep` | 201,931 (77,912 buffers) | 24,855,555 | −17.52 | −14,667 | **did not converge** | — |
| experiment route (pre-CTS) | `grtB` | 122,471 | — | −180.20 (route delay) | −107,694 | legal input | PASS (input) |
| baseline route (pre-CTS) | `grtA` | 122,471 | — | −188.74 | −120,894 | legal input | PASS (input) |

Cells in band after the intervention: **0** (mechanism works). Buffers inserted
by repair: **77,912 vs 26,476 baseline = 3.0×**, because every macro-adjacent
net gets longer when cells can no longer sit in the channels.

## 3. Before / after global route (pre-CTS, like-for-like)

| metric | baseline `grtA` | experiment `grtB` | Δ |
|---|---:|---:|---:|
| instances | 122,471 | 122,471 | 0 |
| nets | 127,941 | 127,941 | 0 |
| total wirelength (µm) | 29,030,459 | 35,270,226 | **+21.5 %** |
| residual congestion | **894,290** | **1,037,403** | **+16.0 %** |
| met1 congestion | 97,469 | 9,870 | −90 % |
| met2 congestion | 410,811 | 518,554 | +26 % |
| met3 congestion | 24,114 | 2,961 | −88 % |
| met4 congestion | 349,764 | 505,584 | **+45 %** |
| met5 congestion | 12,132 | 434 | −96 % |
| top-10-bin concentration | 1.55 % | 5.43 % | +3.5× |
| result | FAIL (GRT-0116) | FAIL (GRT-0116) | both fail |

The experiment's ASCII map (`audit/grtB_ascii.txt`) shows the overflow
concentrated into a few hot bins on the right edge (x ≈ 6,900–7,000 µm,
y ≈ 1,300–2,300 µm) at up to 274 units/bin, vs the baseline's diffuse
pattern. That is the signature of all macro nets being forced to run the full
macro height on met4 to reach cells now confined above the band.

## 4. Comparison against the Phase 7 post-CTS baseline

| metric | RUN-0036 `rep2` (post-CTS) | RUN-0037 experiment (pre-CTS) |
|---|---:|---:|
| residual congestion | 1,057,399 | 1,037,403 |
| instances | 150,875 | 122,471 |
| WNS (placement parasitic) | −15.13 ns | −24.77 ns (pre-repair) |

The experiment does not beat the post-CTS baseline on congestion and is far
worse on timing/area. The post-CTS checkpoint remains the best verified state.

## 5. Rejected attempts (preserved)

1. `e1rep` post-CTS repair + DPL (`logs/15_repair_REJECTED_no_legalization.log`):
   repair inserted 77,912 buffers; detailed placement of 201,931 instances did
   not converge in 35+ minutes at 100 % CPU and was killed. Cause: the blockage
   forces every macro-adjacent net long, the resizer over-buffers, and the
   placer cannot legalize the larger cell set in the reduced legal region.
   Rejected; preserved as evidence.
2. (Implicit) keeping cells in the band is the baseline; emptying it is the
   tested and rejected intervention.

## 6. Conclusion

- The 58,137 in-band cells are a symptom of the floorplan, not a removable
  cause: the 20 µm channels are the only legal area next to macro pins, and
  38.5 % of the cell count fits there because macro area is 22.76 of 24.55 mm².
- Emptying the channels does not reduce overflow; it raises it 16 % and
  concentrates it on met4, because macro pins are on met4 bottom edges and every
  macro net must now traverse the full macro height on met4.
- No placement-only intervention available under the phase constraints (no
  floorplan/macro/RTL/SDC/PDK change) achieves zero overflow.
- Highest verified physical stage for RUN-0037: **pre-CTS global route,
  failing with 1,037,403 residual.** No detailed routing, extracted timing,
  DRC, LVS, IR-drop or signoff claim is made.
- Recommended next phase: **floorplan revision** (wider inter-macro channels,
  macro pins on top/bottom edges, or shorter macro rows), with full legality,
  PDN, CTS and timing re-validation. This is outside this phase's constraints
  and needs its own phase.
