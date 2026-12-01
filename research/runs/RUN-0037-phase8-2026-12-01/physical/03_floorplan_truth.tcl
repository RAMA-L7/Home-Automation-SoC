# RUN-0037 diagnostic 3 — ground truth on the floorplan, from the database itself.
#
# The first probe used RUN-0032's *config* constants and a wrong DBU scale, and
# its answer ("all cells above the band") is inconsistent with the cell area
# (24.3 mm2 of cells cannot fit in the 10.4 mm2 strip above the band). This
# probe reads the actual macro placements, the die/core area and the real
# distribution of standard cells by y, with correct DBU conversion.
#
# Read-only.

source /mnt/d/Home-Automation-SoC/research/runs/RUN-0036-phase7-2026-12-01/physical/physical_config.tcl
read_db $::env(IN_ODB)
set block [[[ord::get_db] getChip] getBlock]
set dbu [$block getDbUnitsPerMicron]

set die [$block getDieArea]
set core [$block getCoreArea]
puts "P8FP dbu_per_um=$dbu"
puts "P8FP die_um=[expr {[$die xMin]/double($dbu)}] [$die yMin]/$dbu] [$die xMax]/$dbu] [$die yMax]/$dbu]"
puts "P8FP die=$die"
puts "P8FP core=$core"

# Macro placement, straight from the DB.
set ymin 1e12; set ymax -1e12; set xmin 1e12; set xmax -1e12
set n 0
foreach inst [$block getInsts] {
  if {![string match "sky130_sram_2kbyte*" [[$inst getMaster] getName]]} { continue }
  incr n
  set b [$inst getBBox]
  foreach {v} [list [$b xMin] [$b yMin] [$b xMax] [$b yMax]] {}
  if {[$b xMin] < $xmin} { set xmin [$b xMin] }
  if {[$b xMax] > $xmax} { set xmax [$b xMax] }
  if {[$b yMin] < $ymin} { set ymin [$b yMin] }
  if {[$b yMax] > $ymax} { set ymax [$b yMax] }
  if {$n <= 4} {
    puts [format "P8FP macro %s bbox_um=%.2f,%.2f - %.2f,%.2f orient=%s" \
      [$inst getName] [expr {[$b xMin]/double($dbu)}] [expr {[$b yMin]/double($dbu)}] \
      [expr {[$b xMax]/double($dbu)}] [expr {[$b yMax]/double($dbu)}] [$inst getOrient]]
  }
}
puts [format "P8FP macro_count=%d x=%.2f..%.2f y=%.2f..%.2f" $n \
  [expr {$xmin/double($dbu)}] [expr {$xmax/double($dbu)}] [expr {$ymin/double($dbu)}] [expr {$ymax/double($dbu)}]]

# Standard-cell y distribution in 250 um bins, plus area per bin.
array set cnt {}
array set area {}
set tot_area 0.0
foreach inst [$block getInsts] {
  if {[string match "sky130_sram_2kbyte*" [[$inst getMaster] getName]]} { continue }
  set b [$inst getBBox]
  set cy [expr {([$b yMin] + [$b yMax]) / 2000.0 / $dbu}]
  set a  [expr {([$b xMax] - [$b xMin]) * ([$b yMax] - [$b yMin]) / double($dbu * $dbu)}]
  set k [expr {int(floor($cy / 250.0)) * 250}]
  incr cnt($k)
  set area($k) [expr {[info exists area($k)] ? $area($k) + $a : $a}]
  set tot_area [expr {$tot_area + $a}]
}
puts [format "P8FP std_cell_area_total=%.0f um2" $tot_area]
foreach k [lsort -integer [array names cnt]] {
  puts [format "P8FP ybin %5d um  cells=%-7d area=%.0f um2" $k $cnt($k) $area($k)]
}
puts "P8FP PASS"
flush stdout
exit 0
