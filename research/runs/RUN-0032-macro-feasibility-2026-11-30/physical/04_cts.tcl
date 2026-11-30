# RUN-0032 stage 4 — clock tree synthesis on the repaired, real-macro database.
#
# CTS is attempted only because stages 1-3 produced a legal placed database;
# if it fails the log says where. Post-CTS timing uses a *propagated* clock and
# placement parasitics — still not routed, so no SPEF and no signoff claim.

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

# CTS inserts buffers after detailed placement has run, so they are not yet
# legalized. Legalize them before checking, otherwise check_placement fails on
# CTS-owned instances rather than on real placement defects.
puts "CTS: legalizing inserted clock buffers"
detailed_placement
set_propagated_clock [all_clocks]
estimate_parasitics -placement

puts "CTS: skew"
report_clock_skew
report_design_area
report_wns
report_tns
report_worst_slack -max
report_check_types -violators -max_slew -max_capacitance
check_placement
puts "CTS-STAGE PASS"

write_def $OUT_DIR/cts.def
write_db  $OUT_DIR/cts.odb
exit 0
