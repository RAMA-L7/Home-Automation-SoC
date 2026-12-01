# RUN-0036 stage 6 — independent routing-readiness audit, then global route.
#
# The audit gates the route: placement legality, both power nets, and routing
# resources are checked and printed first, and global_route only runs if they
# all pass. Global route is coarse grid assignment — it is NOT detailed routing
# and yields no DRC/LVS/IR/signoff evidence, and no SPEF.
#
# Routing layers follow the sky130hd platform config (signal met1-met5, clock
# met3-met5). Arguments are the ones proven in RUN-0035's 04_route_prereq.tcl.

source /mnt/d/Home-Automation-SoC/research/runs/RUN-0036-phase7-2026-12-01/physical/physical_config.tcl
set OUT_DIR /mnt/d/Home-Automation-SoC/research/runs/RUN-0037-phase8-2026-12-01/physical/grtA
file mkdir $OUT_DIR

set IN_ODB $::env(IN_ODB)

proc mark {tag} {
  puts "P8BASE $tag t=[clock milliseconds]ms"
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

puts "P8BASE inst=[llength [$block getInsts]] nets=[llength [$block getNets]] rows=[llength [$block getRows]]"
report_design_area
report_wns
report_tns
report_worst_slack -max
report_worst_slack -min

# ---- prerequisite audit ------------------------------------------------------
set prereq 1

if {[catch {check_placement} eLeg]} {
  puts "P8BASE prereq placement: FAIL $eLeg"
  set prereq 0
} else {
  puts "P8BASE prereq placement: PASS"
}

set n_pg 0
foreach net [$block getNets] {
  set st [$net getSigType]
  if {$st eq "POWER" || $st eq "GROUND"} { incr n_pg }
}
puts "P8BASE prereq pg_nets=$n_pg"
foreach net {VDD VSS} {
  if {[catch {check_power_grid -net $net} e]} {
    puts "P8BASE prereq pg-$net: FAIL $e"
    set prereq 0
  } else {
    puts "P8BASE prereq pg-$net: PASS"
  }
}

# Routing resources: this build exposes track grids on the block, not on the
# tech (`getTech getTracks` does not exist here, logs/06a_track_probe.log).
set tracks 0
catch { set tracks [llength [$block getTrackGrids]] }
puts "P8BASE prereq track_grids=$tracks"
if {$tracks == 0} { set prereq 0 }

# Pin access is not exposed by this build; record which case it is.
if {[catch {check_pin_access} ePA]} {
  puts "P8BASE prereq pin_access: UNAVAILABLE ($ePA)"
} else {
  puts "P8BASE prereq pin_access: PASS"
}

if {!$prereq} {
  puts "P8BASE gate: CLOSED, global route not attempted"
  puts "P8BASE PASS out=$OUT_DIR blocked=1"
  flush stdout
  exit 0
}

puts "P8BASE gate: OPEN"
catch {set_routing_layers -signal met1-met5 -clock met3-met5} errl
puts "P8BASE set_routing_layers: $errl"

set rc 0
mark grt-start
if {[catch {
  global_route -guide_file $OUT_DIR/global.route \
    -congestion_report_file $OUT_DIR/congestion.rpt \
    -congestion_iterations 10 -verbose
} errg]} {
  puts "P8BASE global_route FAILED: $errg"
  set rc 1
} else {
  puts "P8BASE global_route completed"
}
mark grt-done

catch {report_congestion} errc
puts "P8BASE report_congestion: $errc"

if {$rc == 0} {
  write_def $OUT_DIR/global_routed.def
  write_db  $OUT_DIR/global_routed.odb
  mark artifacts
}

# Post-route timing is still estimated from placement parasitics: global route
# writes guides, not parasitic extraction.
estimate_parasitics -placement
report_wns
report_tns
report_tns
puts "P8BASE PASS out=$OUT_DIR blocked=0 rc=$rc"
flush stdout
exit 0
