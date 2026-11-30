# RUN-0034 stage 3b — split-band locality baseline (place only).
#
# The full flow (stage 3) failed on this floorplan: GP1 took 498 s, DPL reported
# padding-check violations, repair_design worsened WNS to -214.32 ns and added
# enough area that the follow-up GP saw 237% utilization. Those results are kept
# in logs/splitband_legal.log.
#
# This stage isolates the locality question: same split-band floorplan, one
# global + detailed placement pass, no repair, write the DB, so driver->pin
# distances can be measured and compared with the 5B baseline.

source /mnt/d/Home-Automation-SoC/research/runs/RUN-0034-pdn-locality-2026-11-30/physical/physical_config.tcl

proc mark {tag} { puts "SPLITB $tag t=[clock milliseconds]ms"; flush stdout }

read_db $IN_DB/floorplan.odb
read_liberty $STD_LIB
read_liberty $MACRO_LIB
source $PLATFORM/setRC.tcl
read_sdc $SDC
mark "db-and-libs"

set block [[[ord::get_db] getChip] getBlock]
set shifted 0
foreach inst [$block getInsts] {
  if {![string match "sky130_sram_2kbyte*" [[$inst getMaster] getName]]} { continue }
  set o [$inst getOrigin]
  set ox [lindex $o 0]
  set oy [lindex $o 1]
  set row [expr {round(($oy - 100000) / 436540.0)}]
  if {$row >= 4 && $row < 8} {
    $inst setPlacementStatus PLACED
    $inst setLocation $ox [expr {$oy + 1308000}]
    $inst setPlacementStatus FIRM
    incr shifted
  }
}
puts "SPLITB shifted macros: $shifted (expected 40)"
if {$shifted != 40} { error "split-band shift moved $shifted macros" }
mark "shift"

estimate_parasitics -placement
global_placement -density 0.30 -pad_left 2 -pad_right 2
mark "gp"
detailed_placement
mark "dpl"

catch {check_placement} err
puts "SPLITB legal: $err"

estimate_parasitics -placement
report_design_area
report_wns
report_tns
report_worst_slack -max
report_worst_slack -min
report_check_types -violators -max_slew -max_capacitance
puts "SPLITB-PLACE PASS"
flush stdout

write_def $OUT_DIR/splitband_placed.def
write_db  $OUT_DIR/splitband_placed.odb
exit 0
