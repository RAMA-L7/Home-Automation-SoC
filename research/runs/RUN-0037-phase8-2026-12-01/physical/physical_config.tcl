# RUN-0037 — Phase 8 configuration.
#
# Inherits libraries/netlist/SDC by sourcing RUN-0036's config (which already
# asserts the RUN-0032 input hashes) but redirects every output to this run so
# the RUN-0036 evidence stays immutable.
set R36 /mnt/d/Home-Automation-SoC/research/runs/RUN-0036-phase7-2026-12-01
source $R36/physical/physical_config.tcl

set RUN     /mnt/d/Home-Automation-SoC/research/runs/RUN-0037-phase8-2026-12-01
set OUT_DIR $RUN/physical/$::env(PHYS_TAG)
file mkdir $OUT_DIR
set IN_ODB_DEFAULT /mnt/d/Home-Automation-SoC/research/runs/RUN-0036-phase7-2026-12-01/physical/rep2/postrep_legal.odb
puts "RUN-0037 config: tag=$::env(PHYS_TAG) out=$OUT_DIR"
flush stdout
