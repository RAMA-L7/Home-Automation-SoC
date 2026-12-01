source /mnt/d/Home-Automation-SoC/research/runs/RUN-0038-phase9-2026-12-01/physical/physical_config.tcl
read_db $OUT_DIR/placed.odb
read_liberty $STD_LIB
read_liberty $MACRO_LIB
source $PLATFORM/setRC.tcl
read_sdc $SDC
set_propagated_clock [all_clocks]
estimate_parasitics -placement
report_design_area
report_wns
report_tns
report_worst_slack -max
report_worst_slack -min
check_placement
puts "REPORT DONE"
exit 0