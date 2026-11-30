# RUN-0033 — report on the legal post-CTS database (leg1/cts_legal.odb).
# Read-only: no DB is written. report_clock_skew is omitted because it SIGSEGVs
# on this post-legalize DB in this OpenROAD build (documented in logs/cts_legal.log).

source /mnt/d/Home-Automation-SoC/research/runs/RUN-0033-physical-bottleneck-2026-11-30/physical/physical_config.tcl

read_db $RUN/physical/leg1/cts_legal.odb
read_liberty $STD_LIB
read_liberty $MACRO_LIB
source $PLATFORM/setRC.tcl
read_sdc $SDC
set_propagated_clock [all_clocks]
estimate_parasitics -placement

set block [[[ord::get_db] getChip] getBlock]
puts "LEGAL-STA inst=[llength [$block getInsts]] nets=[llength [$block getNets]]"
catch {check_placement -verbose} err
puts "LEGAL-STA check_placement: $err"
report_design_area
report_wns
report_tns
report_worst_slack -max
report_worst_slack -min
report_check_types -violators -max_slew -max_capacitance
puts "LEGAL-STA PASS"
flush stdout
exit 0
