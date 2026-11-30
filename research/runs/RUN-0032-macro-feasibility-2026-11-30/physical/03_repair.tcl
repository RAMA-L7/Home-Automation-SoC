# RUN-0032 stage 3 — standard-cell buffer insertion via repair_design.
#
# This is the "broad applicability" experiment for the fanout-splitting idea:
# instead of hand-rewriting the netlist, let OpenROAD's resizer insert buffers
# on every net that violates max_slew/max_capacitance, then measure the same
# two tables as stage 2 on the same placed database.
#
# Note: repair_design never touches macro *electrical* limits; it only adds
# standard cells. The comparison is therefore stage-2 data vs stage-3 data.

source /mnt/d/Home-Automation-SoC/research/runs/RUN-0032-macro-feasibility-2026-11-30/physical/physical_config.tcl

read_db $OUT_DIR/placed.odb
read_liberty $STD_LIB
read_liberty $MACRO_LIB
source $PLATFORM/setRC.tcl
read_sdc $SDC

estimate_parasitics -placement
puts "REPAIR: before counts (with placement parasitics)"
report_check_types -violators -max_slew -max_capacitance
report_wns
report_tns

repair_design -verbose

puts "REPAIR: after counts (with placement parasitics)"
estimate_parasitics -placement
report_design_area
report_wns
report_tns
report_worst_slack -max
report_check_types -violators -max_slew -max_capacitance
puts "REPAIR-STAGE PASS"

write_def $OUT_DIR/repaired.def
write_db  $OUT_DIR/repaired.odb
exit 0
