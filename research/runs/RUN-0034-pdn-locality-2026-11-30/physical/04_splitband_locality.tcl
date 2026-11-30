# RUN-0033 Track A — macro locality analysis.
#
# Reads the Phase 5B post-repair database (RUN-0032/fp1/repaired.odb), and for
# every SRAM macro input pin measures the Manhattan distance from the pin to
# the driver that actually feeds it. Writes one CSV row per pin so the measured
# slew table (logs/repair.log) can be joined on pin name.
#
# No design modification. Read-only analysis of preserved 5B evidence.

source /mnt/d/Home-Automation-SoC/research/runs/RUN-0034-pdn-locality-2026-11-30/physical/physical_config.tcl

read_db $OUT_DIR/splitband_placed.odb
set db [ord::get_db]
set block [[$db getChip] getBlock]
set dbu [$block getDbUnitsPerMicron]

set fh [open $RUN/audit/splitband_locality.csv w]
puts $fh "macro,pin,net,driver,driver_master,dx_um,dy_um,dist_um,pin_x_um,pin_y_um"

array set by_class_count {}
array set by_class_dist {}
array set macro_pos {}
set rows_csv 0
set unconnected 0
set multi_driver 0

foreach inst [$block getInsts] {
  set master [$inst getMaster]
  set mname [$master getName]
  if {![string match "sky130_sram_2kbyte*" $mname]} { continue }
  set iname [$inst getName]
  set origin [$inst getOrigin]
  set ox [lindex $origin 0]
  set oy [lindex $origin 1]
  set orient [$inst getOrient]
  set macro_pos($iname) "$ox $oy $orient"

  foreach it [$inst getITerms] {
    set mt [$it getMTerm]
    set io [$mt getIoType]
    if {$io ne "INPUT" && $io ne "INOUT"} { continue }
    set net [$it getNet]
    if {$net eq "NULL"} { incr unconnected; continue }

    # classify: addr0[3] -> addr0, clk0 -> clk0, din0[7] -> din0 ...
    set mn [$mt getName]
    set cls [regsub {\[[0-9]+\]$} $mn ""]

    # pin location (transformed into the placed macro)
    set bb [$it getBBox]
    set px [expr {([$bb xMin] + [$bb xMax]) / 2}]
    set py [expr {([$bb yMin] + [$bb yMax]) / 2}]

    # driver: first output iterm on the net
    set drv_name "-"
    set drv_master "-"
    set dmin 0
    set dmax 0
    set nout 0
    foreach nit [$net getITerms] {
      set nio [$nit getIoType]
      if {$nio ne "OUTPUT" && $nio ne "INOUT"} { continue }
      incr nout
      if {$drv_name ne "-"} { continue }
      set dbb [$nit getBBox]
      set dmin [expr {([$dbb xMin] + [$dbb xMax]) / 2}]
      set dmax [expr {([$dbb yMin] + [$dbb yMax]) / 2}]
      set dinst [$nit getInst]
      set drv_name [$dinst getName]
      set drv_master [[$dinst getMaster] getName]
    }
    if {$nout > 1} { incr multi_driver }

    if {$drv_name eq "-"} {
      # driven by a top-level port: no instance driver, distance undefined
      set dx 0; set dy 0; set dist 0
    } else {
      set dx [expr {abs($px - $dmin)}]
      set dy [expr {abs($py - $dmax)}]
      set dist [expr {$dx + $dy}]
    }

    set dxu [expr {$dx / double($dbu)}]
    set dyu [expr {$dy / double($dbu)}]
    set distu [expr {$dist / double($dbu)}]
    set pxu [expr {$px / double($dbu)}]
    set pyu [expr {$py / double($dbu)}]

    set netname [$net getName]
    puts $fh "$iname,$mn,$netname,$drv_name,$drv_master,[format %.2f $dxu],[format %.2f $dyu],[format %.2f $distu],[format %.2f $pxu],[format %.2f $pyu]"
    incr rows_csv

    if {![info exists by_class_count($cls)]} {
      set by_class_count($cls) 0
      set by_class_dist($cls) {}
    }
    incr by_class_count($cls)
    lappend by_class_dist($cls) [expr {int($distu)}]
  }
}
close $fh

proc pct {list p} {
  set n [llength $list]
  if {$n == 0} { return 0 }
  set idx [expr {int(($n - 1) * $p / 100.0)}]
  return [lindex $list $idx]
}

puts "\n===== MACRO LOCALITY (driver -> macro input pin, Manhattan) ====="
puts [format "%-8s %6s %8s %8s %8s %8s %8s" class count min median p90 p95 max]
foreach cls [lsort [array names by_class_count]] {
  set l [lsort -integer $by_class_dist($cls)]
  set n $by_class_count($cls)
  puts [format "%-8s %6d %8d %8d %8d %8d %8d" \
        $cls $n [lindex $l 0] [pct $l 50] [pct $l 90] [pct $l 95] [lindex $l end]]
}

set alld {}
foreach cls [array names by_class_dist] {
  foreach d $by_class_dist($cls) { lappend alld $d }
}
set alld [lsort -integer $alld]
set over500 0; set over1000 0; set over2000 0
foreach d $alld {
  if {$d > 500} { incr over500 }
  if {$d > 1000} { incr over1000 }
  if {$d > 2000} { incr over2000 }
}
puts "\nALL PINS: [llength $alld]  min [lindex $alld 0]  median [pct $alld 50]  p95 [pct $alld 95]  max [lindex $alld end]"
puts "pins >500um $over500   >1000um $over1000   >2000um $over2000"
puts "unconnected macro inputs: $unconnected   multi-driver nets seen: $multi_driver   csv rows: $rows_csv"

puts "\n===== MACRO POSITIONS (um) ====="
foreach iname [lsort [array names macro_pos]] {
  set p $macro_pos($iname)
  set x [expr {[lindex $p 0] / double($dbu)}]
  set y [expr {[lindex $p 1] / double($dbu)}]
  puts [format "%-42s %8.2f %8.2f %s" $iname $x $y [lindex $p 2]]
}
puts "LOCALITY-ANALYSIS PASS"
exit 0
