# RUN-0032 stage 4b — legalize the clock-tree buffers and report post-CTS state.
#
# CTS inserts buffers after detailed placement, so the database is illegal until
# it is legalized again (the first combined attempt failed check_placement with
# DPL-0033: 419 overlaps, 129 off-row, 79,644 site-alignment errors).

source /mnt/d/Home-Automation-SoC/research/runs/RUN-0032-macro-feasibility-2026-11-30/physical/physical_config.tcl

read_db $OUT_DIR/cts_unlegalized.odb
read_liberty $STD_LIB
read_liberty $MACRO_LIB
source $PLATFORM/setRC.tcl
read_sdc $SDC
set_propagated_clock [all_clocks]

puts "LEGALIZE: detailed placement"
detailed_placement
puts "LEGALIZE: placement done"
check_placement
puts "LEGALIZE: check done"

estimate_parasitics -placement
report_design_area
report_clock_skew
report_wns
report_tns
report_worst_slack -max
report_check_types -violators -max_slew -max_capacitance
puts "CTS-LEGALIZE PASS"

write_def $OUT_DIR/cts.def
write_db  $OUT_DIR/cts.odb
exit 0
