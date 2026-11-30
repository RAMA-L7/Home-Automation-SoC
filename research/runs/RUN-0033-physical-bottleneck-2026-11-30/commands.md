# RUN-0033 — Commands

Run inside WSL `Ubuntu-24.04`. `OR=/mnt/d/tools/openroad/bin/openroad`,
`RUN=/mnt/d/Home-Automation-SoC/research/runs/RUN-0033-physical-bottleneck-2026-11-30`.
On Windows Git Bash, prefix a WSL command with `cd /mnt/d/Home-Automation-SoC &&`
so MSYS does not path-convert an argument that starts with `/`.

## Analysis and experiments

```bash
cd $RUN
PHYS_TAG=loc1   $OR -no_init -no_splash -exit -threads 8 physical/01_macro_locality.tcl
node audit/locality_join.js

PHYS_TAG=loc2   $OR -no_init -no_splash -exit -threads 8 physical/02_local_repeaters.tcl

PHYS_TAG=chain1 $OR -no_init -no_splash -exit -threads 8 physical/03_repeater_chain.tcl
node audit/chain_results.js
```

## Detailed-placement diagnosis (reproduces the 5B stall)

```bash
# DB copied to /tmp first; stdout unbuffered; RSS sampled; hard stop at 900 s
bash scripts/run_dpl_diag.sh repaired \
  /mnt/d/Home-Automation-SoC/research/runs/RUN-0032-macro-feasibility-2026-11-30/physical/fp1/repaired.odb
# -> Iteration 0..20, illegal cells asymptote at ~43.5k; stopped by operator after ~5 min
```

## Recovery: global re-placement then legalize

```bash
bash scripts/run_replace.sh gp1
# global_placement 63 s, detailed_placement 8.3 s, legal
```

## CTS quality

```bash
PHYS_TAG=cts1 $OR -no_init -no_splash -exit -threads 8 physical/05_cts_analyze.tcl
```

## PDN

```bash
PHYS_TAG=pdn0 PDN_MODE=platform $OR -no_init -no_splash -exit -threads 8 physical/06_pdn.tcl
PHYS_TAG=pdn1 PDN_MODE=rails    $OR -no_init -no_splash -exit -threads 8 physical/06_pdn.tcl

node audit/pdn_macro_overlap.js physical/pdn0/pdn.def --json audit/pdn_overlap_platform.json
node audit/pdn_macro_overlap.js physical/pdn1/pdn.def --json audit/pdn_overlap_rails.json
```

`pdn0`: pdngen OK, PSM-0040 connected, 0/80 macros touch a rail.
`pdn1`: PSM-0043 met4 VDD↔VSS shorts (message limit hit), PSM-0069 failed —
rejected configuration.

## Legal CTS database

```bash
PHYS_TAG=leg1 $OR -no_init -no_splash -exit -threads 8 physical/07_cts_on_legal.tcl
PHYS_TAG=sta1 $OR -no_init -no_splash -exit -threads 8 physical/08_sta_legal_cts.tcl
# leg1: check_placement clean; sta1: 124,184 instances, WNS -25.02 ns, hold +0.12 ns
```

Note: `report_clock_skew` SIGSEGVs on the post-legalize database in this
OpenROAD build. `07` therefore writes `cts_legal.{def,odb}` immediately after
`check_placement`, before any reporting, and does not re-report skew.
