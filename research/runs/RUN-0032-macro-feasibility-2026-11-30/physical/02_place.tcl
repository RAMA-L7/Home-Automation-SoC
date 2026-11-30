# RUN-0032 stage 2 — global + detailed placement with fixed real macros.
#
# Reports the pre-repair electrical state on the placed database so the buffer
# insertion in stage 3 has a measured "before".

source /mnt/d/Home-Automation-SoC/research/runs/RUN-0032-macro-feasibility-2026-11-30/physical/physical_config.tcl

read_db $OUT_DIR/floorplan.odb
read_liberty $STD_LIB
read_liberty $MACRO_LIB
source $PLATFORM/setRC.tcl
read_sdc $SDC

puts "PLACE: global placement"
global_placement -density 0.30 -pad_left 2 -pad_right 2
puts "PLACE: detailed placement"
detailed_placement
check_placement -verbose
estimate_parasitics -placement
report_design_area

puts "\n===== pre-repair setup ====="
report_wns
report_tns
report_worst_slack -max
report_worst_slack -min

puts "\n===== pre-repair design rules ====="
report_check_types -violators -max_slew -max_capacitance

puts "PLACE-STAGE PASS"

write_def $OUT_DIR/placed.def
write_db  $OUT_DIR/placed.odb
exit 0
