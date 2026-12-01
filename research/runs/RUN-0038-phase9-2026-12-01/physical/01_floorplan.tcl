source /mnt/d/Home-Automation-SoC/research/runs/RUN-0038-phase9-2026-12-01/physical/physical_config.tcl

foreach f [list $NETLIST $MACRO_LEF $MACRO_LIB $STD_LIB $TECH_LEF $CELL_LEF $SDC] {
  if {![file isfile $f]} {
    puts "STAGE_FLOORPLAN FAIL missing input $f"
    exit 1
  }
}
puts "INPUT netlist=$NETLIST"

read_liberty $STD_LIB
read_liberty $MACRO_LIB
read_lef $TECH_LEF
read_lef $CELL_LEF
read_lef $MACRO_LEF
read_verilog $NETLIST
link_design has_soc

set block [ord::get_db_block]
set dbu [$block getDbUnitsPerMicron]
puts "DBU_PER_MICRON $dbu"

set insts [$block getInsts]
set macros {}
foreach inst $insts {
  set m [$inst getMaster]
  if {$m eq "NULL"} { continue }
  if {[string equal [$m getType] "BLOCK"]} { lappend macros [$inst getName] }
}
puts "INVENTORY instances=[llength $insts] macros=[llength $macros]"
if {[llength $macros] != 80} {
  puts "STAGE_FLOORPLAN FAIL macros=[llength $macros]"
  exit 1
}

initialize_floorplan \
  -die_area "0 0 $DIE_W $DIE_H" \
  -core_area "$CORE_MARGIN $CORE_MARGIN [expr {$DIE_W-$CORE_MARGIN}] [expr {$DIE_H-$CORE_MARGIN}]" \
  -site unithd
source $PLATFORM/make_tracks.tcl
puts "FLOORPLAN die=${DIE_W}x${DIE_H} macro_grid=${GRID_COLS}x${GRID_ROWS}"

set macros [lsort $macros]
set i 0
foreach name $macros {
  set inst [$block findInst $name]
  set col [expr {$i % $GRID_COLS}]
  set row [expr {$i / $GRID_COLS}]
  set x [expr {$MACRO_X0 + $col * $MACRO_PITCH_X}]
  set y [expr {$MACRO_Y0 + $row * $MACRO_PITCH_Y}]
  $inst setLocation [expr {int(round($x * $dbu))}] [expr {int(round($y * $dbu))}]
  $inst setOrient R0
  $inst setPlacementStatus FIRM
  incr i
}
puts "MACRO_PLACEMENT fixed=$i grid=${GRID_COLS}x${GRID_ROWS}"

cut_rows -halo_width 2.0
place_pins -hor_layers met3 -ver_layers met2
puts "PLACE_PINS done"

report_design_area
write_def $OUT_DIR/floorplan.def
write_db  $OUT_DIR/floorplan.odb
puts "STAGE_FLOORPLAN PASS def=$OUT_DIR/floorplan.def odb=$OUT_DIR/floorplan.odb"
exit 0