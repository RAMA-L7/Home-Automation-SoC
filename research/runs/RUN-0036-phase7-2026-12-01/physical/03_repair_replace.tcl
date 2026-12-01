# RUN-0036 stage 3 — repair_design on the PDN-first placed database, then
# re-place (RUN-0033 Track B established that DPL alone cannot absorb the buffer
# cloud repair_design parks at sink coordinates).
#
# This is the same electrical step RUN-0032 stage 3 ran before CTS, so the
# post-CTS database this run produces is comparable with RUN-0033's leg1
# baseline (WNS -25.02 ns) while carrying a real PDN.

source /mnt/d/Home-Automation-SoC/research/runs/RUN-0036-phase7-2026-12-01/physical/physical_config.tcl

set IN_ODB $::env(IN_ODB)

proc mark {tag} {
  puts "P7REPAIR $tag t=[clock milliseconds]ms"
  flush stdout
}

mark start
read_db $IN_ODB
read_liberty $STD_LIB
read_liberty $MACRO_LIB
source $PLATFORM/setRC.tcl
read_sdc $SDC
mark db-libs

set block [[[ord::get_db] getChip] getBlock]
puts "P7REPAIR inst-before=[llength [$block getInsts]]"
catch {check_placement} e0
puts "P7REPAIR legal-before: $e0"

estimate_parasitics -placement
puts "P7REPAIR before: area/wns/tns/slew"
report_design_area
report_wns
report_tns
report_check_types -violators -max_slew -max_capacitance

# The resizer's buffer set includes the sky130 probe cells (probe_p_8 /
# probec_p_8). Those are LEF/Liberty cells whose PG pins extend outside the
# cell body, so once placed they overlap the neighbouring rail and
# check_power_grid reports PSM-0043 against them: 104 instances / 276 shapes in
# the first attempt of this stage (logs/03_repair_replace.log). They are not
# usable as ordinary buffers, so they are removed from the resizer's candidate
# set. This is a tool-input restriction; no Liberty, LEF or PDK file changes.
set_dont_use [list sky130_fd_sc_hd__probe_p_8 sky130_fd_sc_hd__probec_p_8]

mark repair-start
repair_design -verbose
mark repair-done

# Cells inserted by the resizer are new instances: re-run the block's global
# connection rules so their VPWR/VGND (and the macro vccd1/vssd1) land on the
# power nets before the PDN is checked. Without this 77,648 inserted cells had
# unconnected PG pins.
add_global_connection -net VDD -inst_pattern {.*} -pin_pattern {^VPWR$}  -power
add_global_connection -net VSS -inst_pattern {.*} -pin_pattern {^VGND$}  -ground
add_global_connection -net VDD -inst_pattern {.*} -pin_pattern {^VPB$}   -power
add_global_connection -net VSS -inst_pattern {.*} -pin_pattern {^VNB$}   -ground
add_global_connection -net VDD -inst_pattern {.*} -pin_pattern {^vccd1$} -power
add_global_connection -net VSS -inst_pattern {.*} -pin_pattern {^vssd1$} -ground
global_connect
catch {report_global_connect} eGC
puts "P7REPAIR global_connect: $eGC"

set n_probe 0
foreach inst [$block getInsts] {
  if {[string match "sky130_fd_sc_hd__probe*" [[$inst getMaster] getName]]} { incr n_probe }
}
puts "P7REPAIR probe-cells-in-design=$n_probe"
mark repair-done

puts "P7REPAIR after-repair pre-replace: area/wns/tns"
estimate_parasitics -placement
report_design_area
report_wns
report_tns

catch {check_placement} e1
puts "P7REPAIR legal-post-repair: $e1"

# Re-place: repair_design leaves inserted buffers at their sink coordinates.
global_placement -density 0.30 -pad_left 2 -pad_right 2
mark replace-gp
detailed_placement
mark replace-dpl

catch {check_placement -verbose} e2
puts "P7REPAIR legal-final: $e2"

# Re-assert the global connections after re-placement as well, so the final
# database's PG connectivity does not depend on instance identity.
global_connect

catch {check_power_grid -net VDD} eV
puts "P7REPAIR PG VDD: $eV"
catch {check_power_grid -net VSS} eG
puts "P7REPAIR PG VSS: $eG"

estimate_parasitics -placement
puts "P7REPAIR final: area/wns/tns/slew"
report_design_area
report_wns
report_tns
report_worst_slack -max
report_worst_slack -min
report_check_types -violators -max_slew -max_capacitance
puts "P7REPAIR inst-after=[llength [$block getInsts]]"
mark reported

write_def $OUT_DIR/repaired_placed.def
write_db  $OUT_DIR/repaired_placed.odb
puts "P7REPAIR PASS out=$OUT_DIR"
flush stdout
exit 0