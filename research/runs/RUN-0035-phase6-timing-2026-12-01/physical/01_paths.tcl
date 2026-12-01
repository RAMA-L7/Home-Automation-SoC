# RUN-0035 stage 01 — worst-path extraction from the legal post-CTS database.
#
# Read-only on the 5C database. Produces:
#   audit/paths_max.json  structured (OpenROAD report_checks -format json) worst
#                         setup paths, one path per endpoint, sorted by slack
#   audit/paths_min.json  the same for hold
#   logs/paths_max.rpt    human-readable full-clock paths for the worst 20
#
# NOTE: in this OpenROAD build report_checks prints to stdout and returns an
# empty string, so the `> file` form of the command is used instead of capturing
# the return value. A first attempt that captured the string produced empty
# files; that run's log is preserved as logs/01_paths_firstattempt.log.
#
# The JSON is what the classification script consumes; the text report exists so
# a human can read a path end-to-end without re-running the tool.

source /mnt/d/Home-Automation-SoC/research/runs/RUN-0035-phase6-timing-2026-12-01/physical/physical_config.tcl

proc mark {tag} {
  puts "P6 $tag t=[clock milliseconds]ms"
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
mark "db-libs-parasitics"

report_wns
report_tns
report_worst_slack -max
report_worst_slack -min
report_design_area
mark "summary-reported"

report_checks -path_delay max \
  -group_path_count 400 -endpoint_path_count 1 -sort_by_slack \
  -fields {slew capacitance fanout} -format json -digits 4 -no_line_splits \
  > $RUN/audit/paths_max.json
mark "max-json-written"

report_checks -path_delay max \
  -group_path_count 20 -endpoint_path_count 1 -sort_by_slack \
  -fields {slew capacitance fanout} -format full_clock_expanded -digits 4 -no_line_splits \
  > $RUN/logs/paths_max.rpt
mark "max-text-written"

report_checks -path_delay min \
  -group_path_count 50 -endpoint_path_count 1 -sort_by_slack \
  -fields {slew capacitance fanout} -format json -digits 4 -no_line_splits \
  > $RUN/audit/paths_min.json
mark "min-json-written"

puts "P6 PATHS PASS"
flush stdout
exit 0
