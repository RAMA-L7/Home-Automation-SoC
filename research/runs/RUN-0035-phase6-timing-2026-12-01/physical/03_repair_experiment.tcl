# RUN-0035 stage 03 — the one controlled Phase 6 experiment.
#
# Hypothesis from stages 01/02: the -25.02 ns WNS is 97% one flop cone whose
# 42 ns of cell delay is slew/capacitance amplification, not logic depth or
# macro placement. The chain's weak drivers (_1 / clkbuf_1 / clkbuf_2) each
# take 1-3 ns because they drive 200-260 fF nets at 1-3 ns input slew.
#
# Single isolated change: one `repair_design` resizer pass on the legal
# post-CTS database, using the same libraries, same SDC, same wire RC and same
# placement parasitics as the baseline measurement. No RTL, SDC, Liberty, PDK,
# floorplan or macro change. It may size cells and insert buffers; it does not
# move macros or change the die.
#
# Then legalize (detailed_placement) and measure again. The DB written here is
# a new artifact under RUN-0035; nothing in RUN-0033 is modified.

source /mnt/d/Home-Automation-SoC/research/runs/RUN-0035-phase6-timing-2026-12-01/physical/physical_config.tcl

proc mark {tag} {
  puts "P6 $tag t=[clock milliseconds]ms"
  flush stdout
}
proc insts {} {
  set b [[[ord::get_db] getChip] getBlock]
  return [llength [$b getInsts]]
}

mark "start"
read_db $LEGAL_DB
read_liberty $STD_LIB
read_liberty $MACRO_LIB
source $PLATFORM/setRC.tcl
read_sdc $SDC
set_propagated_clock [all_clocks]
estimate_parasitics -placement
mark "db-ready"
puts "P6 BASELINE inst=[insts]"
report_design_area
report_wns
report_tns
report_worst_slack -max
report_check_types -violators -max_slew -max_capacitance
mark "baseline-reported"

repair_design -verbose
mark "repair-done"
estimate_parasitics -placement
mark "parasitics-refreshed"

puts "P6 POST-REPAIR inst=[insts]"
report_design_area
report_wns
report_tns
report_worst_slack -max
report_check_types -violators -max_slew -max_capacitance
mark "post-repair-reported"

catch {check_placement} err0
puts "P6 legal-before-dpl: $err0"

catch {detailed_placement} err1
puts "P6 dpl: $err1"
mark "dpl-done"

catch {check_placement -verbose} err2
puts "P6 legal-after-dpl: $err2"
estimate_parasitics -placement
puts "P6 POST-LEGALIZE inst=[insts]"
report_design_area
report_wns
report_tns
report_worst_slack -max
report_check_types -violators -max_slew -max_capacitance
mark "post-legalize-reported"

write_def $OUT_DIR/repaired_legal.def
write_db  $OUT_DIR/repaired_legal.odb
mark "artifacts-written"

report_checks -path_delay max \
  -group_path_count 400 -endpoint_path_count 1 -sort_by_slack \
  -fields {slew capacitance fanout} -format json -digits 4 -no_line_splits \
  > $RUN/audit/paths_max_postrepair.json
mark "post-paths-written"

puts "P6 REPAIR PASS"
flush stdout
exit 0
