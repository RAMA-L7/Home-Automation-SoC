# RUN-0032 Physical-Flow Readiness Matrix

What the flow can do today, on the current netlist
(`build/sta/has_soc_gate.v`, sha256 `474922a0…`), with the real PDK SRAM
abstract. `PASS` means the stage ran and produced the artifact named in the
evidence column; it does **not** mean the design meets timing.

| stage | status | command | evidence | what it establishes | limitation |
|---|---|---|---|---|---|
| Netlist ↔ macro pin match | PASS | `node audit/macro_views.js …` | `audit/macro_views.json` | 80 instances, 11 ports each, all widths equal, LEF/Liberty/Verilog/GDS agree | power pins (`vccd1`/`vssd1`) are `pg_pin`, not connected |
| Floorplan w/ real macro | PASS | `01_floorplan.tcl` | `logs/floorplan.log`, `physical/fp1/floorplan.def` | 80 fixed macros place at 683.1×416.54 µm, 0 missing masters, 14,280 rows cut around them | die size is a first-cut 7300×5000 µm, not area-optimised |
| Pin placement | PASS | `place_pins` | `logs/floorplan.log` (49 I/O, 47 with sink) | top-level pins exist for routing | pin order/sides chosen by tool, not reviewed |
| Global placement | PASS | `02_place.tcl` (`global_placement -density 0.30`) | `logs/place.log`, `placed.def` | 44,660 movable cells placed with 80 fixed macros | legalized HPWL 15.36 mm is large; no macro-locality optimisation |
| Detailed placement | PASS | `detailed_placement`, `check_placement` | `logs/place.log` (no DPL-0033) | placement is legal, no overlaps | cells are legal, not timing-driven |
| Placement STA (derived lib) | PASS | `estimate_parasitics -placement`, `report_checks` | `logs/place.log` | WNS −62.27 ns, TNS −202,361 ns | placement parasitics only, ideal clock |
| Placement STA (as-shipped lib) | PASS | `02b_asshipped_sta.tcl` | `logs/asshipped.log` | same 28,816 violations, same WNS/TNS as derived | proves the 0.04 → 0.5 change does not alter placed-design results |
| Buffer insertion | PASS | `03_repair.tcl` (`repair_design`) | `logs/repair.log`, `repaired.def` | 77,788 buffers in 7,664 nets; violations 28,816 → 1,418; WNS −62.27 → −15.57 ns | residual violations are macro input pins |
| CTS (build) | PASS | `04a_cts_build.tcl` | `logs/cts_build.log`, `cts_unlegalized.def` | clock tree on `sys_clk` (3,594 flops + 80 macro `clk0`), 125 clock nets, −2.04 ns skew, propagated clock | not routed; skew from placement parasitics only; database illegal until legalized |
| CTS legalization | NOT COMPLETED | `04b_cts_legalize.tcl` | `logs/cts_legalize.log` (0 bytes — see note) | — | `detailed_placement` on the 122k-instance post-CTS database produced no log output across two attempts (13 min, 11 min) and was stopped; the combined stage stalled the same way at >19 min |
| Post-CTS placement legality | NOT COMPLETED | `04b_cts_legalize.tcl` | `logs/cts_legalize.log` | — | `detailed_placement` did not finish within 13 min on 122k instances; no legal post-CTS DB |
| Routing | NOT RUN | — | — | — | needs PDN first and a legal CTS DB; no signal routing attempted |
| PDN | NOT RUN | — | — | — | sky130hd `pdn.tcl` targets `VPWR`/`VGND`; macro uses `vccd1`/`vssd1`, so a custom grid is required |
| SPEF extraction | NOT RUN | — | — | — | requires routed design |
| DRC / LVS | NOT RUN | — | — | — | requires PDN + routing + GDS stream-out |
| Power / IR analysis | NOT RUN | — | — | — | requires PDN |
| Signoff STA | NOT RUN | — | — | — | no SPEF, no extracted clock, no MMMC |

## Why each blocked row is blocked

* **PDN** — the 80 macros expose `vccd1`/`vssd1` (LEF `USE POWER/GROUND`),
  the standard cells expose `VPWR`/`VGND`. The platform `pdn.tcl` builds straps
  for the latter only. A correct PDN needs per-macro power-pin connection plus a
  ring/strap plan on met4/met5; that is a design decision (IR budget), not a
  script parameter. It was deliberately not rushed in this run.
* **Routing** — `global_route` without power is technically possible but
  produces a result that cannot be signed off and would mislead about congestion
  near macro pins. It is the next stage once PDN exists.
* **Signoff** — every number in this bundle is pre-route. No SPEF, no extracted
  clock, no derating, no MMMC corners. Nothing here is a tapeout claim.

## Reproduce

```bash
cd research/runs/RUN-0032-macro-feasibility-2026-11-30
bash scripts/run_physical.sh          # fp1 tag, WSL OpenROAD
```

Tool: OpenROAD `bazel-nostamp` at `/mnt/d/tools/openroad/bin/openroad`.
Inputs and hashes: `manifest.md`.
