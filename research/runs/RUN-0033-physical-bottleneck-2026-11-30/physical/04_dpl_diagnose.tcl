# RUN-0033 Track B — instrumented detailed-placement diagnosis.
#
# The 5B post-CTS legalization produced 0 bytes of log across 13 and 11 minute
# attempts. This script removes every confounder it can before re-running DPL:
#   * database copied to ext4 (/tmp), so the Windows 9p mount is out of the path
#     (read_db measured 14.2 s from /mnt/d vs 2.3 s from /tmp);
#   * stdout forced line-buffered by the driver (stdbuf -oL -eL), no -log sink;
#   * explicit markers + VmRSS before/after each phase, with flush;
#   * DB_PATH selects the control (pre-CTS repaired.odb) or the post-CTS DB;
#   * optional DPL_MAXDISP bounds the legalizer's displacement.
# It is a diagnostic, not a flow stage: it writes only under RUN-0033.

source /mnt/d/Home-Automation-SoC/research/runs/RUN-0033-physical-bottleneck-2026-11-30/physical/physical_config.tcl

proc rss_kb {} {
  if {![catch {set fh [open /proc/self/status r]} err]} {
    set data [read $fh]
    close $fh
    if {[regexp {VmRSS:\s+(\d+)\s+kB} $data -> kb]} { return $kb }
  }
  return -1
}

proc mark {tag} {
  puts "DPL-DIAG $tag t=[clock milliseconds]ms rss=[rss_kb]kB"
  flush stdout
}

mark "start db=$::env(DB_PATH)"
read_db $::env(DB_PATH)
mark "db-read"
read_liberty $STD_LIB
read_liberty $MACRO_LIB
source $PLATFORM/setRC.tcl
read_sdc $SDC
mark "libs-sdc"
estimate_parasitics -placement
mark "parasitics"

set block [[[ord::get_db] getChip] getBlock]
set ninst [llength [$block getInsts]]
set nrows [llength [$block getRows]]
set core [$block getCoreArea]
puts "DPL-DIAG design inst=$ninst rows=$nrows core=$core"
puts "DPL-DIAG legal-before:"
# check_placement raises DPL-0033 on an illegal DB; that is the expected input
# state here, so capture the report instead of aborting the diagnostic.
catch {check_placement -verbose} err
puts "DPL-DIAG legal-before result: $err"
mark "check-before"

catch {set_debug_level DPL 1} err
puts "DPL-DIAG debug-level: $err"

if {[info exists ::env(DPL_MAXDISP)] && $::env(DPL_MAXDISP) > 0} {
  puts "DPL-DIAG detailed_placement -max_displacement $::env(DPL_MAXDISP)"
  flush stdout
  detailed_placement -max_displacement $::env(DPL_MAXDISP)
} else {
  puts "DPL-DIAG detailed_placement (default displacement)"
  flush stdout
  detailed_placement
}
mark "dpl-returned"

catch {check_placement -verbose} err2
puts "DPL-DIAG legal-after result: $err2"
mark "check-after"
report_design_area
report_wns
report_tns
report_check_types -violators -max_slew -max_capacitance
puts "DPL-DIAG PASS"
flush stdout
exit 0
