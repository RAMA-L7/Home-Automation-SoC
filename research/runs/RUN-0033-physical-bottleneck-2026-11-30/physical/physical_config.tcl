# RUN-0033 physical configuration — Phase 5C bottleneck recovery.
#
# Inherits every library/constraint path from the committed 5B run so the two
# phases cannot drift (same netlist, same derived macro Liberty, same SDC, same
# wire RC). Reads 5B databases read-only; writes only under RUN-0033.
#
# The 5B run directory is preserved unmodified as required by the brief.

set R32 /mnt/d/Home-Automation-SoC/research/runs/RUN-0032-macro-feasibility-2026-11-30
source $R32/physical/physical_config.tcl

set RUN    /mnt/d/Home-Automation-SoC/research/runs/RUN-0033-physical-bottleneck-2026-11-30
set IN_DB  $R32/physical/fp1
set TAG    $::env(PHYS_TAG)
set OUT_DIR $RUN/physical/$TAG
file mkdir $OUT_DIR

# Experiments that must not overwrite each other get their own tag directory.
puts "RUN-0033 config: tag=$TAG out=$OUT_DIR in=$IN_DB"
