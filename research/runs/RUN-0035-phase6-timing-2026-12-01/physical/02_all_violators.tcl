# RUN-0035 stage 02 — all violating setup endpoints, compact form.
#
# Stage 01 reported the 400 worst endpoints and they collapsed onto one
# startpoint, which says the worst path is a single cone but says nothing about
# how the remaining TNS is distributed. This stage dumps every violating
# endpoint in the compact "short" format (startpoint, endpoint, slack) so the
# classification script can attribute TNS by class instead of by worst path.
#
# Read-only on the 5C database.

source /mnt/d/Home-Automation-SoC/research/runs/RUN-0035-phase6-timing-2026-12-01/physical/physical_config.tcl

proc mark {tag} {
  puts "P6 $tag t=[clock milliseconds]ms"
  flush stdout
}

read_db $LEGAL_DB
read_liberty $STD_LIB
read_liberty $MACRO_LIB
source $PLATFORM/setRC.tcl
read_sdc $SDC
set_propagated_clock [all_clocks]
estimate_parasitics -placement
mark "db-ready"

# Wide enough to cover every violating endpoint (5C reported 10,500 violating
# rows for the design, TNS -21,833 ns).
report_checks -path_delay max -group_path_count 20000 -endpoint_path_count 1 \
  -sort_by_slack -slack_max 0 -format end -digits 4 -no_line_splits \
  > $RUN/audit/paths_all_end.txt
mark "short-written"

puts "P6 ALL PASS"
flush stdout
exit 0
