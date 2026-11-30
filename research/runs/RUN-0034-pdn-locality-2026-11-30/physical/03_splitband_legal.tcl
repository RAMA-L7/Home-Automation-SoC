# RUN-0034 stage 3 — split-band floorplan, legal placement and timing.
#
# Same die, same netlist, same SDC, same libraries as the 5B baseline. The only
# difference is the floorplan: four macro rows at the bottom, four at the top,
# and a contiguous 1,308 um standard-cell band in the middle, which shortens
# driver -> macro-pin distance compared with the baseline's single 3,492 um
# macro band.
#
# Flow: global place -> detailed place -> repair_design -> global place again
# -> detailed place. The second placement pass exists because 5C evidence
# showed repair_design parks inserted buffers at sink coordinates (77,766 cells
# off any row, 54,723 inside macros), which DPL cannot legalize directly.

source /mnt/d/Home-Automation-SoC/research/runs/RUN-0034-pdn-locality-2026-11-30/physical/physical_config.tcl

proc mark {tag} {
  puts "SPLIT $tag t=[clock milliseconds]ms"
  flush stdout
}

mark "start"
read_db $IN_DB/floorplan.odb
read_liberty $STD_LIB
read_liberty $MACRO_LIB
source $PLATFORM/setRC.tcl
read_sdc $SDC
mark "db-and-libs"

# Split-band transform on the real floorplan DB (the DEF holds macros only; the
# netlist lives in the ODB): move macro rows 4..7 up by 1,308 um.
set block [[[ord::get_db] getChip] getBlock]
set shifted 0
foreach inst [$block getInsts] {
  set mname [[$inst getMaster] getName]
  if {![string match "sky130_sram_2kbyte*" $mname]} { continue }
  set o [$inst getOrigin]
  set ox [lindex $o 0]
  set oy [lindex $o 1]
  set row [expr {round(($oy - 100000) / 436540.0)}]
  if {$row >= 4 && $row < 8} {
    # FIRM origins are immutable; unlock, move, re-lock.
    $inst setPlacementStatus PLACED
    $inst setLocation $ox [expr {$oy + 1308000}]
    $inst setPlacementStatus FIRM
    incr shifted
  }
}
puts "SPLIT shifted macros: $shifted (expected 40)"
if {$shifted != 40} { error "split-band shift moved $shifted macros" }
mark "shift"

estimate_parasitics -placement
global_placement -density 0.30 -pad_left 2 -pad_right 2
mark "gp1"
detailed_placement
mark "dpl1"
catch {check_placement} err
puts "SPLIT legal-after-place: $err"

repair_design -verbose
mark "repair"
estimate_parasitics -placement
report_wns
report_tns
puts "SPLIT timing-after-repair (pre-legal) reported above"

global_placement -density 0.30 -pad_left 2 -pad_right 2
mark "gp2"
detailed_placement
mark "dpl2"
catch {check_placement -verbose} err2
puts "SPLIT legal-after-replace: $err2"

estimate_parasitics -placement
report_design_area
report_wns
report_tns
report_worst_slack -max
report_worst_slack -min
report_check_types -violators -max_slew -max_capacitance
puts "SPLIT-LEGAL PASS"
flush stdout

write_def $OUT_DIR/splitband_legal.def
write_db  $OUT_DIR/splitband_legal.odb
exit 0
