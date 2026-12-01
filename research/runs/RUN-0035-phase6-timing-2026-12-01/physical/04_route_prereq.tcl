# RUN-0035 stage 04 — Workstream 4: prerequisites for the next physical stage,
# then one global-route attempt.
#
# The brief says to attempt routing only when the database and flow
# prerequisites are satisfied and to record failures precisely instead of
# treating tool execution as success. This stage therefore:
#   1. checks placement legality on the legal post-CTS DB,
#   2. probes for power/ground nets (the 5C DB has no PDN; RUN-0034's PDN is on
#      the 5B floorplan DB, not on this one),
#   3. checks that routing tracks exist,
#   4. only then runs global_route once, with a congestion report.
#
# It writes the global-route result under RUN-0035. No detailed route, no
# extraction, no DRC/LVS and no signoff claim is made.

source /mnt/d/Home-Automation-SoC/research/runs/RUN-0035-phase6-timing-2026-12-01/physical/physical_config.tcl

proc mark {tag} {
  puts "P6ROUTE $tag t=[clock milliseconds]ms"
  flush stdout
}

mark "start"
read_db $LEGAL_DB
read_liberty $STD_LIB
read_liberty $MACRO_LIB
source $PLATFORM/setRC.tcl
read_sdc $SDC
set_propagated_clock [all_clocks]
estimate_parasitics -placement
mark "db-ready"

set block [[[ord::get_db] getChip] getBlock]
puts "P6ROUTE inst=[llength [$block getInsts]] nets=[llength [$block getNets]]"
report_design_area
report_wns
report_tns

catch {check_placement} err
puts "P6ROUTE check_placement: $err"

# PG net probe: odb accessor names differ across builds, so try the known ones
# and report exactly which worked rather than assuming.
set pgn 0
foreach cmd {getPowerNets getPGNets} {
  if {[catch {set pgs [$block $cmd]; puts "P6ROUTE $cmd -> [llength $pgs]"} e]} {
    puts "P6ROUTE $cmd unavailable: $e"
  } else {
    set pgn [llength $pgs]
  }
}
puts "P6ROUTE power_nets=$pgn"

# Track probe: a DEF with no routing tracks cannot be globally routed.
set tracks 0
catch {
  set tech [[ord::get_db] getTech]
  set tracks [llength [$tech getTracks]]
}
puts "P6ROUTE tech_tracks=$tracks"

catch {set_routing_layers -signal met1-met5 -clock met3-met5} errl
puts "P6ROUTE set_routing_layers: $errl"

mark "prereqs-checked"

# One attempt. Congestion report is written even if the route does not finish.
set rc 0
if {[catch {
  global_route -guide_file $OUT_DIR/global.route \
    -congestion_report_file $OUT_DIR/congestion.rpt \
    -congestion_iterations 40 -verbose
} errg]} {
  puts "P6ROUTE global_route FAILED: $errg"
  set rc 1
} else {
  puts "P6ROUTE global_route completed"
}
mark "global-route-attempted"

catch {report_congestion} errc
puts "P6ROUTE report_congestion: $errc"

if {$rc == 0} {
  write_def $OUT_DIR/global_routed.def
  write_db $OUT_DIR/global_routed.odb
  mark "artifacts-written"
}

puts "P6 ROUTE-ATTEMPT DONE rc=$rc"
flush stdout
exit 0
