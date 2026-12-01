# RUN-0035 — Phase 6 configuration (timing diagnosis and architecture recovery).
#
# Inherits netlist / SDC / libraries / wire RC from RUN-0032 (5B) exactly as
# RUN-0033 did, and reads the RUN-0033 legal post-CTS database read-only.
# Writes only under RUN-0035.
#
# No RTL, SDC, Liberty, PDK, macro-electrical or baseline change.

set R32 /mnt/d/Home-Automation-SoC/research/runs/RUN-0032-macro-feasibility-2026-11-30
set R33 /mnt/d/Home-Automation-SoC/research/runs/RUN-0033-physical-bottleneck-2026-11-30
set R34 /mnt/d/Home-Automation-SoC/research/runs/RUN-0034-pdn-locality-2026-11-30
source $R32/physical/physical_config.tcl

set RUN      /mnt/d/Home-Automation-SoC/research/runs/RUN-0035-phase6-timing-2026-12-01
set IN_DB    $R33/physical/leg1
set R33_DB   $R33/physical
set R34_DB   $R34/physical
set TAG      $::env(PHYS_TAG)
set OUT_DIR  $RUN/physical/$TAG
file mkdir $OUT_DIR

# The legal post-CTS database produced by 5C (read-only input for Phase 6).
set LEGAL_DB $R33/physical/leg1/cts_legal.odb

puts "RUN-0035 config: tag=$TAG out=$OUT_DIR legal=$LEGAL_DB"
