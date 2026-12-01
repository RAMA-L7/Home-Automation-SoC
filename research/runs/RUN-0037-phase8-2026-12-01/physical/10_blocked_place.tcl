# RUN-0037 stage 1 — the controlled intervention: keep standard cells out of the
# macro band.
#
# Evidence: 58,137 of 150,875 standard cells (38.5 %) were placed with y < 3572 um,
# i.e. inside the macro band, which is 92.7 % macro and whose only free area is
# 20 um wide channels. Those channels are exactly where the 7,823 nets that reach
# the macros' met4 bottom-edge pins must run, and 83 % of the global-route
# overflow markers came from cells-to-cells nets crossing the same region.
#
# One change: a hard placement blockage over the band, then re-place. Nothing else
# moves: same netlist, same SDC, same libraries, same macro positions, same PDN,
# same global-placement density and pads as RUN-0036.
#
# Starts from RUN-0036's pre-CTS repaired database (122,471 instances, legal,
# PDN-complete) so the comparison reuses the same electrical state before
# placement.

source /mnt/d/Home-Automation-SoC/research/runs/RUN-0037-phase8-2026-12-01/physical/physical_config.tcl

set IN_ODB $::env(IN_ODB)
set BAND_TOP_DBU [expr {int(3572.32 * 1000)}]
set DIE_W_DBU 7300000

proc mark {tag} {
  puts "P8PLACE $tag t=[clock milliseconds]ms"
  flush stdout
}

mark start
read_db $IN_ODB
read_liberty $STD_LIB
read_liberty $MACRO_LIB
source $PLATFORM/setRC.tcl
read_sdc $SDC
mark db-libs

set block [[[ord::get_db] getChip] getBlock]

# Count cells in the band before the change (the measurement the decision rests on).
proc count_in_band {block top_db } {
  set n 0
  foreach inst [$block getInsts] {
    if {[string match "sky130_sram_2kbyte*" [[$inst getMaster] getName]]} { continue }
    set b [$inst getBBox]
    if {[$b yMin] < $top_db} { incr n }
  }
  return $n
}

puts "P8PLACE cells_in_band_before=[count_in_band $block $BAND_TOP_DBU]"

# The one change: hard blockage over the macro band.
catch {odb::dbBlockage_create $block 0 0 $DIE_W_DBU $BAND_TOP_DBU} eBlk
puts "P8PLACE blockage: $eBlk"
puts "P8PLACE blockages_now=[llength [$block getBlockages]]"

mark blockage-added

global_placement -density 0.30 -pad_left 2 -pad_right 2
mark global-placement
detailed_placement
mark detailed-placement

catch {check_placement -verbose} e1
puts "P8PLACE legal: $e1"
puts "P8PLACE cells_in_band_after=[count_in_band $block $BAND_TOP_DBU]"

catch {check_power_grid -net VDD} eV
puts "P8PLACE PG VDD: $eV"
catch {check_power_grid -net VSS} eG
puts "P8PLACE PG VSS: $eG"

estimate_parasitics -placement
report_design_area
report_wns
report_tns
report_worst_slack -max
puts "P8PLACE inst=[llength [$block getInsts]]"
mark reported

write_def $OUT_DIR/placed_blocked.def
write_db  $OUT_DIR/placed_blocked.odb
puts "P8PLACE PASS out=$OUT_DIR"
flush stdout
exit 0
