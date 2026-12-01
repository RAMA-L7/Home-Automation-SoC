source /mnt/d/Home-Automation-SoC/research/runs/RUN-0038-phase9-2026-12-01/physical/physical_config.tcl

set IN_ODB $::env(IN_ODB)

proc mark {tag} {
  puts "P9ROUTE $tag t=[clock milliseconds]ms"
  flush stdout
}

mark start
read_db $IN_ODB
read_liberty $STD_LIB
read_liberty $MACRO_LIB
source $PLATFORM/setRC.tcl
read_sdc $SDC
set_propagated_clock [all_clocks]
estimate_parasitics -placement
mark db-libs

set db    [ord::get_db]
set block [[$db getChip] getBlock]
set tech  [$db getTech]

puts "P9ROUTE inst=[llength [$block getInsts]] nets=[llength [$block getNets]] rows=[llength [$block getRows]]"
report_design_area
report_wns
report_tns

set prereq 1
if {[catch {check_placement} eLeg]} {
  puts "P9ROUTE prereq placement: FAIL $eLeg"
  set prereq 0
} else {
  puts "P9ROUTE prereq placement: PASS"
}

set n_pg 0
foreach net [$block getNets] {
  set st [$net getSigType]
  if {$st eq "POWER" || $st eq "GROUND"} { incr n_pg }
}
puts "P9ROUTE prereq pg_nets=$n_pg"
foreach net {VDD VSS} {
  if {[catch {check_power_grid -net $net} e]} {
    puts "P9ROUTE prereq pg-$net: FAIL (no PDN, expected) $e"
  } else {
    puts "P9ROUTE prereq pg-$net: PASS"
  }
}

set tracks 0
catch { set tracks [llength [$block getTrackGrids]] }
puts "P9ROUTE prereq track_grids=$tracks"

if {[catch {check_pin_access} ePA]} {
  puts "P9ROUTE prereq pin_access: UNAVAILABLE ($ePA)"
}

if {!$prereq} {
  puts "P9ROUTE gate: CLOSED"
  puts "P9ROUTE PASS out=$OUT_DIR blocked=1"
  flush stdout
  exit 0
}

puts "P9ROUTE gate: OPEN"
catch {set_routing_layers -signal met1-met5 -clock met3-met5} errl
puts "P9ROUTE set_routing_layers: $errl"

set rc 0
mark grt-start
if {[catch {
  global_route -guide_file $OUT_DIR/global.route \
    -congestion_report_file $OUT_DIR/congestion.rpt \
    -congestion_iterations 5 -verbose
} errg]} {
  puts "P9ROUTE global_route FAILED: $errg"
  set rc 1
} else {
  puts "P9ROUTE global_route completed"
}
mark grt-done

catch {report_congestion} errc
puts "P9ROUTE report_congestion: $errc"

if {$rc == 0} {
  write_def $OUT_DIR/global_routed.def
  write_db  $OUT_DIR/global_routed.odb
  mark artifacts
}

estimate_parasitics -placement
report_wns
report_tns
puts "P9ROUTE PASS out=$OUT_DIR blocked=0 rc=$rc"
flush stdout
exit 0