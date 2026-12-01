# RUN-0036 stage 4 — CTS on the repaired, PDN-complete database.
#
# Identical CTS options to RUN-0033 stage 7 so the clock tree is comparable with
# the leg1 baseline. report_clock_skew is deliberately not called: it SIGSEGVs
# on post-legalize databases in this OpenROAD build (documented in RUN-0033).

source /mnt/d/Home-Automation-SoC/research/runs/RUN-0037-phase8-2026-12-01/physical/physical_config.tcl

set IN_ODB $::env(IN_ODB)

proc mark {tag} {
  puts "P8CTS $tag t=[clock milliseconds]ms"
  flush stdout
}

mark start
read_db $IN_ODB
read_liberty $STD_LIB
read_liberty $MACRO_LIB
source $PLATFORM/setRC.tcl
read_sdc $SDC
estimate_parasitics -placement
mark db-libs-parasitics

set block [[[ord::get_db] getChip] getBlock]
puts "P8CTS inst-before=[llength [$block getInsts]]"

mark cts-start
clock_tree_synthesis \
  -buf_list {sky130_fd_sc_hd__clkbuf_2 sky130_fd_sc_hd__clkbuf_4 sky130_fd_sc_hd__clkbuf_8} \
  -root_buf sky130_fd_sc_hd__clkbuf_8 \
  -wire_unit 20 \
  -sink_clustering_enable
mark cts-built
repair_clock_nets
set_propagated_clock [all_clocks]
estimate_parasitics -placement
mark clock-repaired

puts "P8CTS post-cts: area/wns/tns"
report_design_area
report_wns
report_tns
report_check_types -violators -max_slew -max_capacitance

catch {check_placement} e0
puts "P8CTS legal-before: $e0"
detailed_placement
mark dpl-done
catch {check_placement -verbose} e1
puts "P8CTS legal-after: $e1"

catch {check_power_grid -net VDD} eV
puts "P8CTS PG VDD: $eV"
catch {check_power_grid -net VSS} eG
puts "P8CTS PG VSS: $eG"

estimate_parasitics -placement
puts "P8CTS final: area/wns/tns"
report_design_area
report_wns
report_tns
report_worst_slack -max
report_worst_slack -min
puts "P8CTS inst-after=[llength [$block getInsts]]"
mark reported

write_def $OUT_DIR/cts_legal.def
write_db  $OUT_DIR/cts_legal.odb
puts "P8CTS PASS out=$OUT_DIR"
flush stdout
exit 0