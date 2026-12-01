# RUN-0038 — Manifest

## Inputs (read-only, hash-verified)
- Netlist: build/sta/has_soc_gate.v (sha256 474922a0...)
- SDC: physical/config/physical_constraints.sdc (sha256 ddd021c9...)
- Macro lib: RUN-0032 lib (sha256 0ecbaab9...)
- Macro LEF, tech/cell LEF, std lib: unchanged
- Baseline checkpoint: RUN-0036 rep2 (postrep_legal.odb) for comparison only

## Scripts
- physical/physical_config.tcl
- physical/01_floorplan.tcl
- physical/02_place.tcl
- physical/03_route_prereq.tcl (congestion_iterations 5)
- physical/99_report_placed.tcl
- audit/geom_analysis.py
- audit/insert_phase9.py

## Logs
- logs/ (01_floorplan not separately saved; placement via sync; 03_route.log)

## Physical artifacts (gitignored)
- physical/fp1/floorplan.odb/.def, placed.odb/.def, global_routed.odb/.def (if produced), congestion.rpt, global.route

## Audit artifacts
- audit/geom_variants.json

## Tool
- OpenROAD (WSL Ubuntu-24.04), threads 8