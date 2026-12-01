# RUN-0035 — Commands

Run inside WSL `Ubuntu-24.04`, from `/mnt/d/Home-Automation-SoC`.
`R=research/runs/RUN-0035-phase6-timing-2026-12-01`.
On Git Bash, prefix the WSL command with `cd /mnt/d/Home-Automation-SoC &&` so
MSYS does not path-convert an argument that starts with `/`.

## 1. Path extraction (read-only on the 5C database)

```bash
PHYS_TAG=p1 openroad -no_init -no_splash -exit -threads 8 $R/physical/01_paths.tcl
# -> audit/paths_max.json (400 worst setup paths, full pins)
#    audit/paths_min.json, logs/paths_max.rpt
```

A first attempt captured `report_checks`' return value and produced 1-byte
files, because this build prints the report to stdout and returns ""; that log
is preserved as `logs/01_paths_firstattempt.log.gz`. The stage now uses the
command's own `> file` form.

```bash
PHYS_TAG=p2 openroad -no_init -no_splash -exit -threads 8 $R/physical/02_all_violators.tcl
# -> audit/paths_all_end.txt (every violating endpoint: required, actual, slack)
```

The first version of stage 02 used `-format short` (startpoint/endpoint, no
slack); it is kept as `audit/paths_all_short.txt` and used only to pair
startpoints with endpoints, since the two text forms are emitted in the same
order.

## 2. Classification

```bash
node $R/audit/classify_paths.js                       # -> path_classes.json/.csv
node $R/audit/classify_endpoints.js                   # -> endpoint_classes.json
node $R/audit/macro_arch.js                           # -> macro_arch.json
node $R/audit/classify_paths.js paths_max_postrepair.json _postrepair
```

## 3. Controlled experiment (one `repair_design` pass)

```bash
PHYS_TAG=rep1 openroad -no_init -no_splash -exit -threads 8 $R/physical/03_repair_experiment.tcl
# -> physical/rep1/repaired_legal.{def,odb}, audit/paths_max_postrepair.json
# -> logs/03_repair_long.log  (the complete run; 2700 s shell cap)
```

The first attempt (`logs/03_repair.log`) used a 900 s cap; the legalizer was
still converging at 353 illegal cells, so it was killed and not used.

Residual legality, pass 2 and pass 3:

```bash
PHYS_TAG=rep2 IN_ODB=$PWD/$R/physical/rep1/repaired_legal.odb \
  openroad -no_init -no_splash -exit -threads 8 $R/physical/05_legalize_residual.tcl
# 18 -> 1 overlap

PHYS_TAG=rep3 IN_ODB=$PWD/$R/physical/rep2/repaired_legal2.odb \
  openroad -no_init -no_splash -exit -threads 8 $R/physical/05_legalize_residual.tcl
# 1 -> 0 overlaps; check_placement clean; WNS -13.84, TNS -12,289.88
```

## 4. PDN overlay test (rejected)

```bash
PHYS_TAG=pdn1 IN_ODB=$PWD/$R/physical/rep3/repaired_legal2.odb \
  openroad -no_init -no_splash -exit -threads 8 $R/physical/06_pdn_on_repaired.tcl
# pdngen OK (160/160 macro PG), then 431 PSM-0043 shorts / 123 instances,
# PSM-0069 on VDD and VSS -> artifact rejected
```

## 5. Not run

`physical/04_route_prereq.tcl` is prepared but deliberately not executed: its
power-grid prerequisite fails (§4), and the brief forbids treating a route of a
non-PDN database as progress. It performs legality/PG/track probes and one
`global_route` with a congestion report when the prerequisite is met.
