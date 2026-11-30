# RUN-0034 — Phase 5D configuration.
#
# Inherits netlist/SDC/libraries from 5B (RUN-0032) and reads 5B floorplan plus
# the 5C legal databases read-only. Writes only under RUN-0034.
# No RTL, SDC, Liberty, PDK or macro-electrical change.

set R32 /mnt/d/Home-Automation-SoC/research/runs/RUN-0032-macro-feasibility-2026-11-30
set R33 /mnt/d/Home-Automation-SoC/research/runs/RUN-0033-physical-bottleneck-2026-11-30
source $R32/physical/physical_config.tcl

set RUN     /mnt/d/Home-Automation-SoC/research/runs/RUN-0034-pdn-locality-2026-11-30
set IN_DB   $R32/physical/fp1
set R33_DB  $R33/physical
set TAG     $::env(PHYS_TAG)
set OUT_DIR $RUN/physical/$TAG
file mkdir $OUT_DIR
puts "RUN-0034 config: tag=$TAG out=$OUT_DIR"
