# RUN-0037 — Manifest

## Inputs (read-only, hashes verified at Phase 7 baseline)

- `research/runs/RUN-0036-phase7-2026-12-01/physical/p2b/repaired_placed.odb` — pre-CTS repaired checkpoint (122,471 instances, legal, PDN).
- `research/runs/RUN-0036-phase7-2026-12-01/physical/rep2/postrep_legal.odb` / `.def` — post-CTS checkpoint (150,875 instances, legal, PDN).
- `research/runs/RUN-0036-phase7-2026-12-01/physical/grt/congestion.rpt` — 20,000-marker congestion report.
- RUN-0032 netlist / SDC / libraries (unchanged, verified by RUN-0036 hash asserts).

## Scripts

- `physical/physical_config.tcl` — RUN-0037 config (sources RUN-0036 config, redirects `RUN`/`OUT_DIR`).
- `physical/10_blocked_place.tcl` — intervention placement.
- `physical/14_cts_on_pdn_blocked.tcl` — CTS on blocked placement.
- `physical/15_postcts_repair_legal_blocked.tcl` — post-CTS repair (rejected, killed).
- `physical/16_route_prereq_blocked.tcl` — experiment route (grtB).
- `physical/16_route_A_baseline.tcl` — like-for-like pre-CTS baseline route (grtA).
- `audit/parse_congestion.js` — marker spatial parser.
- `audit/macro_lef_probe.sh`, `audit/lef_dump.sh` — macro LEF facts.

## Logs

- `logs/10_blocked_place.log`
- `logs/14_cts.log`
- `logs/15_repair.log`, `logs/15_repair_REJECTED_no_legalization.log`
- `logs/16_route_B_blocked.log`
- `logs/16_route_A_baseline.log`

## Audit artifacts

- `audit/congestion_spatial.json`, `congestion_ascii.txt`, `congestion_bins100.csv` (RUN-0036 baseline report).
- `audit/grtA_spatial.json`, `grtA_ascii.txt`, `grtA_bins100.csv`.
- `audit/grtB_spatial.json`, `grtB_ascii.txt`, `grtB_bins100.csv`.
- `audit/macro_nets.csv` (7,823 macro nets), `audit/marker_nets.csv`.
- `audit/cell_y_hist.txt`.
- `audit/macro_lef_probe.sh`, `audit/lef_dump.sh`.

## Physical databases / DEFs

- `physical/e1/placed_blocked.odb` (+ `.def`) — blocked placement (legal, 0 cells in band, PG clean).
- `physical/e1cts/cts_legal.odb` (+ `.def`) — CTS on blocked placement.
- `physical/grtA/` — baseline pre-CTS route (congestion.rpt, routed DEF/ODB).
- `physical/grtB/` — experiment pre-CTS route (congestion.rpt, routed DEF/ODB).

## Tool / environment

- OpenROAD (thread count 8), WSL Ubuntu-24.04, 7 GB RAM (~4 GB free).
- DBU 1000/µm; DEF coordinates in nm.
- `set_routing_layers -signal met1-met5 -clock met3-met5`,
  `global_route -congestion_iterations 10` (identical for grtA and grtB).
- `estimate_parasitics -placement` with `sky130hd/setRC.tcl`, clk 20 ns.

## Outcome

- Highest verified physical stage: pre-CTS global route (grtB), **FAIL**, residual
  1,037,403. Post-CTS chain for the intervention did not converge.
- No zero-overflow route produced. No detailed routing / extracted timing / DRC /
  LVS / IR-drop / signoff claim.
- Baseline comparison unchanged: RUN-0036 `rep2` residual 1,057,399.
