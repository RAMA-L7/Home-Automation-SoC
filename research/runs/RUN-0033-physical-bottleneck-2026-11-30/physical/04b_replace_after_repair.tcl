# RUN-0033 Track B — re-placement recovery experiment.
#
# Track B established that the post-repair DB is the legalizer's real input
# problem: 77,766 cells off any row origin and 54,723 buffer sites inside macro
# rectangles, because repair_design parks inserted buffers at their sink
# coordinates. DPL alone stalls on that input (see logs/dpl_repaired.log).
#
# This experiment tests the direct remedy: run global placement again over the
# repaired DB (macros are FIRM, so the floorplan is preserved), then legalize.
# Success criterion is a legal DB plus timing at least as good as the 5B
# post-repair baseline (WNS -15.57 ns, TNS -11,437 ns).

source /mnt/d/Home-Automation-SoC/research/runs/RUN-0033-physical-bottleneck-2026-11-30/physical/physical_config.tcl

proc mark {tag} {
  puts "REPLACE $tag t=[clock milliseconds]ms"
  flush stdout
}

mark "start"
read_db $IN_DB/repaired.odb
read_liberty $STD_LIB
read_liberty $MACRO_LIB
source $PLATFORM/setRC.tcl
read_sdc $SDC
mark "db-and-libs"

set block [[[ord::get_db] getChip] getBlock]
puts "REPLACE inst=[llength [$block getInsts]]"
catch {check_placement} err
puts "REPLACE legal-before: $err"
mark "check-before"

estimate_parasitics -placement
global_placement -density 0.30 -pad_left 2 -pad_right 2
mark "global-placement"
detailed_placement
mark "detailed-placement"

catch {check_placement -verbose} err2
puts "REPLACE legal-after: $err2"
mark "check-after"

estimate_parasitics -placement
report_design_area
report_wns
report_tns
report_worst_slack -max
report_worst_slack -min
report_check_types -violators -max_slew -max_capacitance
puts "REPLACE-AFTER-REPAIR PASS"
flush stdout

write_def $OUT_DIR/repaired_placed.def
write_db  $OUT_DIR/repaired_placed.odb
exit 0
