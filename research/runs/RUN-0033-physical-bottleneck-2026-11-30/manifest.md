# RUN-0033 — Manifest

## Provenance

| item | value |
|---|---|
| base commit | `d5b4245` (Phase 5B), preserved unmodified |
| earlier baseline | `920d9b4` |
| phase | 5C, post-deadline (deadline 2026-11-28T12:17:36Z) |
| date | 2026-11-30 |
| host | Windows 11 + WSL2 `Ubuntu-24.04`, 8 cores, 7 GB RAM |
| OpenROAD | `/mnt/d/tools/openroad/bin/openroad`, `bazel-nostamp` |
| PDK | volare `0fe599b2afb6708d281543108caf8310912f54af`, `sky130A` |
| platform | `/mnt/d/tools/OpenROAD-flow-scripts/flow/platforms/sky130hd` |

## Inputs (read-only)

| input | sha256 |
|---|---|
| `build/sta/has_soc_gate.v` | `474922a079f21b1080c3a980bd90fa142ee8d94e9b1e19dcbb18b1b0aaba67bd` |
| `physical/config/physical_constraints.sdc` | `ddd021c9c62751a3d881c1ea7d300f7f2aed3b91217301db87659631afbd3db7` |
| derived macro Liberty (0.04 → 0.5 ns) | `0ecbaab921c7bbfe6e46b8bedd4df2a7eb1ffbd37692271a1291705be44bf13d` |
| 5B databases | `RUN-0032/physical/fp1/{floorplan,placed,repaired,cts_unlegalized}.{def,odb}` |

No PDK file, no macro electrical constraint, no RTL and no SDC was modified.
The derived Liberty is the 5B artifact, reused verbatim.

## Stages

| script | tag | purpose | outcome |
|---|---|---|---|
| `physical/01_macro_locality.tcl` | `loc1` | driver distance per macro pin | 4,720 pins measured |
| `physical/02_local_repeaters.tcl` | `loc2` | load-end repeaters at 1,370 pins | no change |
| `physical/03_repeater_chain.tcl` | `chain1` | K = 4/8/16/32 distributed chains | all clean at ≤1.27 mm stages |
| `physical/04_dpl_diagnose.tcl` | — | instrumented DPL on pre-CTS DB | confirmed stall, 20 iterations |
| `physical/04b_replace_after_repair.tcl` | `gp1` | GP + DPL recovery | legal, WNS −25.34 ns |
| `physical/05_cts_analyze.tcl` | `cts1` | CTS topology / latency / skew | 5.01–7.19 ns, 2.10 ns skew |
| `physical/06_pdn.tcl` | `pdn0` / `pdn1` | PDN platform / rail straps | 0/80 rails; straps rejected |
| `physical/07_cts_on_legal.tcl` | `leg1` | CTS + legalization | **legal CTS DB** |
| `physical/08_sta_legal_cts.tcl` | `sta1` | independent report on it | legal, WNS −25.02 ns |

## Artifacts

Committed: all `audit/*` (CSV/JSON/JS), `logs/*`, `physical/*.tcl`,
`physical/RESULTS.md`, this manifest, `commands.md`, `README.md`.

Local-only and gitignored (`research/runs/*/physical/*/`):
`physical/{loc1,loc2,chain1,pdn0,pdn1,gp1,leg1}/` DEF and ODB files
(`gp1/repaired_placed.odb` ≈67 MB, `leg1/cts_legal.odb` ≈68 MB). They are
regenerable with the scripts and commands above; `cts_legal.odb` is the
deliverable artifact and is verified in `logs/sta_legal_cts.log`.

## Measurements intentionally absent

No routed/SPEF timing, no IR drop, no DRC/LVS, no PDN-complete claim: the macro
PG rails are still physically unconnected (`audit/pdn_overlap_*.json`).
