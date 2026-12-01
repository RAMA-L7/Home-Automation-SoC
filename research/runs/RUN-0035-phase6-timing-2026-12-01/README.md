# RUN-0035 — Phase 6: physical timing diagnosis and one targeted repair

Date: 2026-12-01
Baseline commit: `b04a700` (RUN-0032/0033/0034 preserved read-only)
Input database: RUN-0033 `physical/leg1/cts_legal.odb` (legal post-CTS, WNS −25.02 ns)
Scope: classify the actual post-CTS critical paths, investigate the architecture
options that could act on them, run one controlled change, and establish the
next viable physical stage. No RTL, SDC, Liberty, PDK, floorplan or macro change.

## Question

Phase 5 ended with a legal post-CTS database at WNS −25.02 ns, 1,541 violating
endpoints and TNS −21,833 ns, but with no path-level evidence of *why*. The
open hypotheses were long macro-to-core paths, macro address distribution,
excess buffer stages, clock insertion/skew, macro placement, logic depth, and
missing routed parasitics. Phase 6 had to pick the dominant one by measurement
and act on it once, without spending another phase on audits.

## Answer in one paragraph

The −25.02 ns is **not** macro locality, macro address distribution or clock
skew. **97.4 % of setup TNS is a single flop cone** (1,366 of 1,541 violating
endpoints, all launched by `_57006_/Q`); flop→flop paths carry 99.3 % of TNS and
all macro endpoint paths together carry **0.7 %** (84 `addr0` endpoints, worst
−2.86 ns). The top paths are 73–77 stages with **98 % of delay in cells**, but
those cells are slow because their input slews are 1–3 ns: the source net is
264 fF over 1.1 mm, and 16 resizer buffers alone add 9.07 ns. One isolated
`repair_design` pass on the untouched legal database (762 cells resized, 26,615
buffers on 5,128 nets, +1.31 % area) cuts **WNS to −13.84 ns and TNS to
−12,290 ns**, reduces worst macro-input slew **43.74 → 0.69 ns**, and yields a
fully legal database after three legalizer passes. What remains is stage depth:
the same cone is still 82 stages and 32.4 ns of cell delay. Routing was **not**
attempted: PDN added on top of an already-placed database shorts to 123 cell
instances (431 shapes), so the next physical stage must place on a
PDN-complete database rather than add PDN afterwards.

## Results

| # | Workstream | Result |
|---|---|---|
| 1 | Path classification | 1,541 violating endpoints, TNS −21,833 ns; **97.4 % from `_57006_/Q`**; 99.3 % flop→flop, 0.7 % macro |
| 2 | Architecture investigation | `addr1` is 18 nets fanning out 35–45 × over 3.4 mm (median); `csb0/1` already bank-local (fanout 1, ≤744 µm); macro classes are 0.7 % of TNS |
| 3 | Controlled experiment | `repair_design` only: **WNS −25.02 → −13.84 ns**, **TNS −21,833 → −12,290 ns**, area +1.31 %, worst macro slew 43.74 → 0.69 ns, legal after 3 DPL passes |
| 4 | Next physical stage | PDN after placement is invalid (431 shorts / 123 instances); routing prerequisites are **not** met; next step is a PDN-first flow order |

## Contents

| path | what it is |
|---|---|
| `RESULTS.md` | measured tables for all four workstreams |
| `manifest.md` | inputs, hashes, tools, artifacts, what is local-only |
| `commands.md` | exact commands |
| `audit/classify_paths.js` | path classifier (cell/net delay split, stages, buffers, distance, clock insertion) |
| `audit/classify_endpoints.js` | TNS attribution by endpoint class |
| `audit/macro_arch.js` | macro address/control fansout and distances |
| `audit/paths_max.json` | 400 worst setup paths, full pin-by-pin (OpenROAD `-format json`) |
| `audit/paths_max_postrepair.json` | the same after the repair experiment |
| `audit/paths_all_end.txt` | every violating endpoint with slack (`-format end`) |
| `audit/path_classes*.json/.csv` | per-path classes, before and after |
| `audit/endpoint_classes.json` | TNS share by endpoint class |
| `audit/startpoint_tns.json` | TNS share by startpoint (24 cones) |
| `audit/macro_arch.json` | macro input pin / net / fanout / distance per class |
| `physical/01`–`06` | path extraction, all-violator dump, repair experiment, route-prereq (not run), residual legalize, PDN overlay (rejected) |
| `logs/` | OpenROAD logs; `03_repair_long.log` is the complete experiment |

## Reproduce

Inside WSL Ubuntu-24.04, from `/mnt/d/Home-Automation-SoC`:

```bash
R=research/runs/RUN-0035-phase6-timing-2026-12-01
PHYS_TAG=p1   openroad -no_init -no_splash -exit -threads 8 $R/physical/01_paths.tcl
PHYS_TAG=p2   openroad -no_init -no_splash -exit -threads 8 $R/physical/02_all_violators.tcl
node $R/audit/classify_paths.js
node $R/audit/classify_endpoints.js
node $R/audit/macro_arch.js
PHYS_TAG=rep1 openroad -no_init -no_splash -exit -threads 8 $R/physical/03_repair_experiment.tcl
PHYS_TAG=rep2 IN_ODB=$PWD/$R/physical/rep1/repaired_legal.odb   openroad ... $R/physical/05_legalize_residual.tcl
PHYS_TAG=rep3 IN_ODB=$PWD/$R/physical/rep2/repaired_legal2.odb   openroad ... $R/physical/05_legalize_residual.tcl
node $R/audit/classify_paths.js paths_max_postrepair.json _postrepair
PHYS_TAG=pdn1 IN_ODB=$PWD/$R/physical/rep3/repaired_legal2.odb   openroad ... $R/physical/06_pdn_on_repaired.tcl
```

## What is not claimed

No route, SPEF, extraction, DRC/LVS, IR-drop or signoff result. All timing is
`estimate_parasitics -placement` with `sky130hd/setRC.tcl`, identical before and
after, so before/after is comparable but is not routed timing. The repair
experiment is a physical change (buffer insertion and cell sizing) and the
netlist logic is unchanged by construction; no gate-level equivalence proof was
run. The PDN overlay artifact `physical/pdn1/` is a **rejected** experiment
(431 shorts) and must not be used. The legal repaired DB `rep3/repaired_legal2.odb`
is legal in placement, not routed and not PDN-complete.
