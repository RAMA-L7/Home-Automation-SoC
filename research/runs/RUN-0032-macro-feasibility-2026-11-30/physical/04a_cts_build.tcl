# RUN-0032 stage 4a — build the clock tree only.
#
# Split from 04b because the combined stage was observed to spend >19 min
# inside one of the post-CTS steps without flushing the log, and the phases
# need to be attributed rather than guessed. This stage stops right after
# clock-net repair, so 4b can legalize and report separately.

source /mnt/d/Home-Automation-SoC/research/runs/RUN-0032-macro-feasibility-2026-11-30/physical/physical_config.tcl

read_db $OUT_DIR/repaired.odb
read_liberty $STD_LIB
read_liberty $MACRO_LIB
source $PLATFORM/setRC.tcl
read_sdc $SDC
estimate_parasitics -placement

puts "CTS: building tree"
clock_tree_synthesis \
  -buf_list {sky130_fd_sc_hd__clkbuf_2 sky130_fd_sc_hd__clkbuf_4 sky130_fd_sc_hd__clkbuf_8} \
  -root_buf sky130_fd_sc_hd__clkbuf_8 \
  -wire_unit 20 \
  -sink_clustering_enable
puts "CTS: tree built"

repair_clock_nets
puts "CTS: clock nets repaired"

set_propagated_clock [all_clocks]
puts "CTS: propagated clock set"
estimate_parasitics -placement
puts "CTS: parasitics estimated"

report_clock_skew
report_design_area
report_wns
report_tns
puts "CTS-BUILD PASS"

write_def $OUT_DIR/cts_unlegalized.def
write_db  $OUT_DIR/cts_unlegalized.odb
exit 0
