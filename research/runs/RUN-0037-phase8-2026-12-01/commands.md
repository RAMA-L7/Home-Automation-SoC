# RUN-0037 — Commands

All OpenROAD runs executed as:
```
wsl.exe -d Ubuntu-24.04 -- bash -c 'cd /mnt/d/Home-Automation-SoC; \
  PHYS_TAG=<tag> IN_ODB=<odb> setsid nohup openroad -no_init -no_splash -exit -threads 8 \
  research/runs/RUN-0037-phase8-2026-12-01/physical/<script>.tcl \
  > research/runs/RUN-0037-phase8-2026-12-01/logs/<log>.log 2>&1 < /dev/null &'
```
(plain `nohup` under `bash -lc` dies; `setsid nohup ... &` survives.)

## Stage commands

```
# 1. intervention placement
PHYS_TAG=e1 IN_ODB=.../RUN-0036/.../p2b/repaired_placed.odb openroad ... 10_blocked_place.tcl

# 2. CTS
PHYS_TAG=e1cts IN_ODB=.../RUN-0037/.../e1/placed_blocked.odb openroad ... 14_cts_on_pdn_blocked.tcl

# 3. post-CTS repair (REJECTED, killed after 35+ min)
PHYS_TAG=e1rep IN_ODB=.../RUN-0037/.../e1cts/cts_legal.odb openroad ... 15_postcts_repair_legal_blocked.tcl

# 4. experiment global route (grtB)
PHYS_TAG=grtB IN_ODB=.../RUN-0037/.../e1/placed_blocked.odb openroad ... 16_route_prereq_blocked.tcl

# 5. like-for-like pre-CTS baseline global route (grtA)
PHYS_TAG=A IN_ODB=.../RUN-0036/.../p2b/repaired_placed.odb openroad ... 16_route_A_baseline.tcl
```

## Audit commands

```
node audit/parse_congestion.js physical/grt/congestion.rpt audit congestion
node audit/parse_congestion.js physical/grtA/congestion.rpt audit grtA
node audit/parse_congestion.js physical/grtB/congestion.rpt audit grtB
awk '...' ../../RUN-0036/.../rep2/postrep_legal.def > audit/cell_y_hist.txt
```

## Baseline hash verification

RUN-0036 config asserts the RUN-0032 netlist/SDC/liberty hashes; RUN-0037's
config sources it unchanged, so the same asserts apply.
