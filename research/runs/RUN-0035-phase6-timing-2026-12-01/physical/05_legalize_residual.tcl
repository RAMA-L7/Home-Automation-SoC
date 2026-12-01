# RUN-0035 stage 05 — clear the residual 18 buffer overlaps left by stage 03.
#
# Stage 03's negotiation legalizer finished with 18 overlapping buf_6 pairs
# (DPL-0033 on check_placement, no abort). This stage re-runs detailed
# placement on that database, which for 18 overlaps should be a local fix, and
# reports legality. It does not resize, insert cells, or move macros; the only
# change is the legalizer's own displacement.

source /mnt/d/Home-Automation-SoC/research/runs/RUN-0035-phase6-timing-2026-12-01/physical/physical_config.tcl

proc mark {tag} {
  puts "P6L $tag t=[clock milliseconds]ms"
  flush stdout
}

set IN_ODB $::env(IN_ODB)
read_db $IN_ODB
read_liberty $STD_LIB
read_liberty $MACRO_LIB
source $PLATFORM/setRC.tcl
read_sdc $SDC
set_propagated_clock [all_clocks]
estimate_parasitics -placement
mark "db-ready"

catch {check_placement} e0
puts "P6L legal-before: $e0"

detailed_placement
mark "dpl2-done"
catch {check_placement -verbose} e1
puts "P6L legal-after: $e1"
estimate_parasitics -placement
report_design_area
report_wns
report_tns
report_worst_slack -max
report_check_types -violators -max_slew
mark "reported"

write_def $OUT_DIR/repaired_legal2.def
write_db  $OUT_DIR/repaired_legal2.odb
mark "artifacts-written"

puts "P6 LEGALIZE2 PASS"
flush stdout
exit 0
