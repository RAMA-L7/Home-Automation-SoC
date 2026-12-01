# RUN-0035 — Manifest

## Tools

| tool | version / path |
|---|---|
| OpenROAD | `/usr/local/bin/openroad`, `bazel-nostamp` build (WSL Ubuntu-24.04) |
| Node.js | v22.23.4 (report/classification scripts) |
| PDK | sky130A `0fe599b2afb6708d281543108caf8310912f54af` (volare) |
| platform | `/mnt/d/tools/OpenROAD-flow-scripts/flow/platforms/sky130hd` |

## Inputs (read-only)

| input | sha256 |
|---|---|
| gate netlist `build/sta/has_soc_gate.v` | `474922a079f21b1080c3a980bd90fa142ee8d94e9b1e19dcbb18b1b0aaba67bd` |
| constraints `physical/config/physical_constraints.sdc` | `ddd021c9c62751a3d881c1ea7d300f7f2aed3b91217301db87659631afbd3db7` |
| legal CTS DB `RUN-0033/physical/leg1/cts_legal.odb` | `12eb9f98828b59d1d187d8eadc2d1f1d9fc9974c3ff7f45540f270784fd8c381` |
| macro Liberty | `RUN-0032/lib/sky130_sram_2kbyte_1rw1r_32x512_8_TT_1p8V_25C_derived.lib` |
| std Liberty | `sky130_fd_sc_hd__tt_025C_1v80.lib` |
| wire RC | `sky130hd/setRC.tcl` |
| macro locality table | `RUN-0033/audit/macro_locality.csv` |

## Produced (text, tracked)

| artifact | sha256 |
|---|---|
| `audit/paths_max.json` | `8498d7f57caac26b66ee40e2cb3024ea2bdd970e957c990f320bd6b1b5c58f39` |
| `audit/paths_max_postrepair.json` | `0878d4c5123b93bab9618bd7fbdd7a5418bb20b2d43a1bcde39c30f5fe2b5281` |
| `audit/path_classes.json`, `path_classes_postrepair.json` | JSON summaries of the above |
| `audit/paths_all_end.txt` | every violating endpoint (1,541) with slack |
| `audit/endpoint_classes.json`, `startpoint_tns.json`, `macro_arch.json` | TNS and fanout attribution |

## Produced (local only, git-ignored)

| artifact | sha256 | status |
|---|---|---|
| `physical/rep3/repaired_legal2.odb` | `c0e6c1b4d4fb2400c3fea650edb36351cbcb3ff82f63d1c0a75ef433d0ade2c6` | legal repaired DB (not routed, no PDN) |
| `physical/rep3/repaired_legal2.def` | — | same DB, DEF |
| `physical/pdn1/pdn_platform.def` | `b30d3d789461417f6517e8f3e2b464a53f371a99501f117fc0bb75d85ceef251` | **rejected** (431 shorts) |
| `physical/pdn1/pdn_platform.odb` | — | **rejected** |

`physical/rep1` and `physical/rep2` are intermediate legalizer passes (18 and 1
overlapping pairs); they are kept for reproducibility and are not used as
results.

## Provenance notes

- The netlist hash above is the one RUN-0032 recorded. RUN-0030's Kogge-Stone
  netlist is `build/sta/has_soc_gate_ks.v`, sha256 `0153b949…`; both files have
  the same 44,660-cell type histogram and the same instance names, i.e. the
  physical netlist already contains the post-RUN-0030 logic. No RTL change was
  made in this run.
- The baseline `max_slew` of 43.74 ns is from RUN-0033's
  `logs/sta_legal_cts.log` on the same database; this run's stage 01 did not
  re-run `report_check_types`, so that number is cited, not re-measured here.
- `report_clock_skew` is not used: it SIGSEGVs on the post-legalize database in
  this build. Skew in `RESULTS.md` is capture minus launch arrival from the
  JSON clock paths.
