# RUN-0033 Track A experiment — bank-local repeaters at the failing macro pins.
#
# Hypothesis: the residual macro-pin slew violations are a locality problem: the
# last repeater on the net is far from the macro pin. Test: for every macro input
# pin that violated max_slew after 5B repair (audit/violating_macro_pins.txt,
# 1,370 pins extracted from the 5B log), insert one buf_8 immediately before the
# load and place it in the routing channel directly below the macro pin, i.e.
# within ~10 um of the pin instead of millimetres away.
#
# Controlled comparison: same database, same libraries, same parasitics mode,
# same SDC; only the 1,370 local repeaters differ. Buffers are placed but not
# row-legalized (DPL is separately diagnosed), so all numbers are placement
# estimates, exactly like the 5B baseline.
#
# Writes only into RUN-0033.

source /mnt/d/Home-Automation-SoC/research/runs/RUN-0033-physical-bottleneck-2026-11-30/physical/physical_config.tcl

read_db $IN_DB/repaired.odb
read_liberty $STD_LIB
read_liberty $MACRO_LIB
source $PLATFORM/setRC.tcl
read_sdc $SDC
estimate_parasitics -placement

set block [[[ord::get_db] getChip] getBlock]
set db [ord::get_db]
set dbu [$block getDbUnitsPerMicron]
set master [$db findMaster sky130_fd_sc_hd__buf_8]

puts "\n===== BEFORE: macro-pin design rules ====="
report_wns
report_tns
report_check_types -violators -max_slew -max_capacitance
flush stdout

# ---- load the failing pin list -------------------------------------------
set fh [open /mnt/d/Home-Automation-SoC/research/runs/RUN-0033-physical-bottleneck-2026-11-30/audit/violating_macro_pins.txt r]
array set want {}
set nwant 0
foreach line [split [read $fh] \n] {
  set line [string trim $line]
  if {$line eq ""} { continue }
  set want($line) 1
  incr nwant
}
close $fh
puts "wanted failing pins: $nwant"

# ---- insert + place repeaters --------------------------------------------
set site 460
set inserted 0
set missing 0
set fh [open $RUN/audit/local_repeaters.csv w]
puts $fh "macro,pin,buffer,buf_x_um,buf_y_um,pin_x_um,pin_y_um,dist_um"

foreach inst [$block getInsts] {
  set mname [[$inst getMaster] getName]
  if {![string match "sky130_sram_2kbyte*" $mname]} { continue }
  set iname [$inst getName]
  set key_inst [string map {\\ ""} $iname]
  set origin [$inst getOrigin]
  set oy [lindex $origin 1]

  foreach it [$inst getITerms] {
    set mt [$it getMTerm]
    set io [$mt getIoType]
    if {$io ne "INPUT"} { continue }
    set mn [$mt getName]
    set key "$key_inst/$mn"
    if {![info exists want($key)]} { continue }

    set net [$it getNet]
    if {$net eq "NULL"} { incr missing; continue }
    set bb [$it getBBox]
    set px [expr {([$bb xMin] + [$bb xMax]) / 2}]
    set py [expr {([$bb yMin] + [$bb yMax]) / 2}]

    set newinst [$net insertBufferBeforeLoad $it $master]
    set newinst [lindex $newinst 0]

    # channel directly under the macro: 8 um below the macro's lower edge, x
    # under the pin, snapped to the 0.46 um site grid.
    set bx [expr {int($px / double($site)) * $site + $site / 2}]
    set by [expr {$oy - 8000}]
    $newinst setLocation $bx $by
    $newinst setPlacementStatus PLACED
    incr inserted

    set bname [$newinst getName]
    set dist [expr {(abs($px - $bx) + abs($py - $by)) / double($dbu)}]
    puts $fh [format "%s,%s,%s,%.2f,%.2f,%.2f,%.2f,%.2f" \
      $iname $mn $bname \
      [expr {$bx / double($dbu)}] [expr {$by / double($dbu)}] \
      [expr {$px / double($dbu)}] [expr {$py / double($dbu)}] $dist]
  }
}
close $fh
puts "inserted local repeaters: $inserted   (missing net: $missing)"

puts "\n===== AFTER: local repeaters in place ====="
estimate_parasitics -placement
report_design_area
report_wns
report_tns
report_worst_slack -max
report_worst_slack -min
report_check_types -violators -max_slew -max_capacitance
puts "LOCAL-REPEATER PASS"
flush stdout

write_def $OUT_DIR/local_repeaters.def
write_db  $OUT_DIR/local_repeaters.odb
exit 0
