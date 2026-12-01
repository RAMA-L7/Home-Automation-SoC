source /mnt/d/Home-Automation-SoC/research/runs/RUN-0038-phase9-2026-12-01/physical/physical_config.tcl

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

puts "\n===== pre-repair design rules ====="
report_check_types -violators -max_slew -max_capacitance

puts "\nPLACE-STAGE PASS"
write_def $OUT_DIR/placed.def
write_db  $OUT_DIR/placed.odb
exit 0