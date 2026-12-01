# RUN-0037 stage 1 — where are the cells, in physical regions that matter for the
# routing channels?
#
# RUN-0036's global route left 1,057,399 residual congestion with 95 % of the
# congestion markers inside macro bounding boxes. Before changing anything, count
# standard cells and their area in three regions:
#   * inside a macro footprint (illegal for cells; should be 0)
#   * the macro band's inter-macro channels (20 um gaps between macro rows/cols)
#   * above the band (the intended cell region)
# and the same for instances that touch a macro pin net.
#
# Read-only. Writes a DEF for nothing; prints the audit.

source /mnt/d/Home-Automation-SoC/research/runs/RUN-0036-phase7-2026-12-01/physical/physical_config.tcl

set IN_ODB $::env(IN_ODB)
read_db $IN_ODB

set block [[[ord::get_db] getChip] getBlock]

# Floorplan constants (RUN-0032/RUN-0036 config; unchanged in this run).
set MACRO_W 683.1
set MACRO_H 416.54
set MACRO_PX 703.1
set MACRO_PY 436.54
set COLS 10
set ROWS 8
set X0 100
set Y0 100
set BAND_TOP [expr {$Y0 + ($ROWS - 1) * $MACRO_PY + $MACRO_H}]

proc region_of {cx cy} {
  global MACRO_W MACRO_H MACRO_PX MACRO_PY COLS ROWS X0 Y0 BAND_TOP
  set fx [expr {($cx - $X0) / $MACRO_PX}]
  set fy [expr {($cy - $Y0) / $MACRO_PY}]
  set cx_i [expr {int(floor($fx))}]
  set cy_i [expr {int(floor($fy))}]
  if {$cx_i >= 0 && $cy_i >= 0 && $cx_i < $COLS && $cy_i < $ROWS} {
    set mx [expr {$X0 + $cx_i * $MACRO_PX}]
    set my [expr {$Y0 + $cy_i * $MACRO_PY}]
    if {$cx >= $mx && $cx <= $mx + $MACRO_W && $cy >= $my && $cy <= $my + $MACRO_H} {
      return inside_macro
    }
  }
  if {$cy >= $Y0 && $cy <= $BAND_TOP} { return band_channel }
  return above_band
}

array set n_inst {inside_macro 0 band_channel 0 above_band 0}
array set a_inst {inside_macro 0.0 band_channel 0.0 above_band 0.0}
set macro_n 0

foreach inst [$block getInsts] {
  set m [[$inst getMaster] getName]
  if {[string match "sky130_sram_2kbyte*" $m]} { incr macro_n; continue }
  set bbox [$inst getBBox]
  set cx [expr {([$bbox xMin] + [$bbox xMax]) / 2000000.0}]
  set cy [expr {([$bbox yMin] + [$bbox yMax]) / 2000000.0}]
  set r [region_of $cx $cy]
  incr n_inst($r)
  set a_inst($r) [expr {$a_inst($r) + ([$bbox xMax] - [$bbox xMin]) * ([$bbox yMax] - [$bbox yMin]) / 1e12}]
}
puts "P8REG macros=$macro_n band_top=$BAND_TOP"
foreach r {inside_macro band_channel above_band} {
  puts [format "P8REG %-13s instances=%-7d cell_area=%.0f um2" $r $n_inst($r) $a_inst($r)]
}

# Channel geometry: what fraction of the band is actually free of macros?
set band_area [expr {($COLS * $MACRO_PX) * ($ROWS * $MACRO_PY)}]
set macro_area [expr {$COLS * $ROWS * $MACRO_W * $MACRO_H}]
puts [format "P8REG band_area=%.0f um2 macro_area=%.0f um2 macro_coverage=%.2f%%" \
      $band_area $macro_area [expr {100.0 * $macro_area / $band_area}]]
puts [format "P8REG channel_width_x=%.2f um channel_width_y=%.2f um" \
      [expr {$MACRO_PX - $MACRO_W}] [expr {$MACRO_PY - $MACRO_H}]]

# Nets that must reach a macro: the demand that has to cross the channels.
set macro_net_names {}
set macro_pins 0
foreach inst [$block getInsts] {
  if {![string match "sky130_sram_2kbyte*" [[$inst getMaster] getName]]} { continue }
  foreach it [$inst getITerms] {
    set net [$it getNet]
    if {$net eq "NULL"} { continue }
    set sig [$net getSigType]
    if {$sig eq "POWER" || $sig eq "GROUND"} { continue }
    incr macro_pins
    lappend macro_net_names [$net getName]
  }
}
set uniq [llength [lsort -unique $macro_net_names]]
puts "P8REG macro_signal_pins=$macro_pins uniq_macro_nets=$uniq"

# Routing blockage inventory by layer, as GRT sees it.
set obst [$block getObstructions]
puts "P8REG block_obstructions=[llength $obst]"
foreach o $obst {
  if {[catch {set l [$o getBlockLayer]}]} { continue }
}
puts "P8REG PASS"
flush stdout
exit 0
