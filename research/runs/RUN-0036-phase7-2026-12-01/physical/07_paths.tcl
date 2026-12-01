# RUN-0036 stage 7 — worst-path extraction from the final legal database, for
# the post-repair path classes (the same measurement RUN-0035 made before it).
#
# report_checks prints to stdout in this build and returns an empty string, so
# the `> file` form is used. Read-only.

source /mnt/d/Home-Automation-SoC/research/runs/RUN-0036-phase7-2026-12-01/physical/physical_config.tcl

set IN_ODB $::env(IN_ODB)

proc mark {tag} {
  puts "P7PATHS $tag t=[clock milliseconds]ms"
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

report_wns
report_tns
report_worst_slack -max
report_worst_slack -min
report_design_area
mark summary

report_checks -path_delay max \
  -group_path_count 400 -endpoint_path_count 1 -sort_by_slack \
  -fields {slew capacitance fanout} -format json -digits 4 -no_line_splits \
  > $RUN/audit/paths_max_final.json
mark max-json

report_checks -path_delay max \
  -group_path_count 20 -endpoint_path_count 1 -sort_by_slack \
  -fields {slew capacitance fanout} -format full_clock_expanded -digits 4 -no_line_splits \
  > $RUN/logs/paths_max_final.rpt
mark max-text

puts "P7PATHS PASS"
flush stdout
exit 0
