# RUN-0036 stage 5 — the Phase 6 winner, now on a PDN-complete database.
#
# RUN-0035 measured one repair_design pass after CTS at -11.18 ns of WNS
# (-25.02 -> -13.84 ns) but could not carry it forward, because the database it
# produced had no PDN and the PDN overlay onto it shorted. Here the same pass
# runs on a database that already has the verified power grid, so the result can
# be routed.
#
# repair_design parks buffers at sink coordinates, so legalization follows.
# It must be detailed placement only: a global re-place here would move the CTS
# clock buffers and destroy the clock tree, which is exactly what the first
# attempt of this stage did (WNS -15.12 -> -27.00 ns,
# logs/05_postcts_repair.log). RUN-0033's re-place precedent was pre-CTS.
# Legalization is iterated until check_placement is clean; RUN-0035 needed
# three passes.

source /mnt/d/Home-Automation-SoC/research/runs/RUN-0037-phase8-2026-12-01/physical/physical_config.tcl

set IN_ODB $::env(IN_ODB)

proc mark {tag} {
  puts "P8POSTREP $tag t=[clock milliseconds]ms"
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

set block [[[ord::get_db] getChip] getBlock]
puts "P8POSTREP inst-before=[llength [$block getInsts]]"
puts "P8POSTREP before: area/wns/tns"
report_design_area
report_wns
report_tns
report_check_types -violators -max_slew -max_capacitance

# Probe cells are not usable as buffers: their PG pins extend outside the cell
# body and short to the neighbouring rail (measured in stage 3). Restrict the
# resizer's candidate set. Tool input only; no Liberty/LEF/PDK change.
set_dont_use [list sky130_fd_sc_hd__probe_p_8 sky130_fd_sc_hd__probec_p_8]

mark repair-start
repair_design -verbose
mark repair-done

# Newly inserted cells need the block's PG connection rules re-applied.
add_global_connection -net VDD -inst_pattern {.*} -pin_pattern {^VPWR$}  -power
add_global_connection -net VSS -inst_pattern {.*} -pin_pattern {^VGND$}  -ground
add_global_connection -net VDD -inst_pattern {.*} -pin_pattern {^VPB$}   -power
add_global_connection -net VSS -inst_pattern {.*} -pin_pattern {^VNB$}   -ground
add_global_connection -net VDD -inst_pattern {.*} -pin_pattern {^vccd1$} -power
add_global_connection -net VSS -inst_pattern {.*} -pin_pattern {^vssd1$} -ground
global_connect
set n_probe 0
foreach inst [$block getInsts] {
  if {[string match "sky130_fd_sc_hd__probe*" [[$inst getMaster] getName]]} { incr n_probe }
}
puts "P8POSTREP probe-cells-in-design=$n_probe"
estimate_parasitics -placement
puts "P8POSTREP after-repair (pre-replace): area/wns/tns"
report_design_area
report_wns
report_tns
puts "P8POSTREP inst-post-repair=[llength [$block getInsts]]"

# Detailed placement only (clock tree preserved). Each pass is reported so a
# residual overlap count is visible instead of being assumed away.
for {set pass 1} {$pass <= 5} {incr pass} {
  detailed_placement
  mark dpl-pass-$pass
  if {![catch {check_placement} e]} {
    puts "P8POSTREP legal-pass-$pass CLEAN"
    break
  } else {
    puts "P8POSTREP legal-pass-$pass residual: $e"
  }
}
global_connect
catch {check_placement -verbose} eFinal
puts "P8POSTREP legal-final: $eFinal"

catch {check_power_grid -net VDD} eV
puts "P8POSTREP PG VDD: $eV"
catch {check_power_grid -net VSS} eG
puts "P8POSTREP PG VSS: $eG"

estimate_parasitics -placement
puts "P8POSTREP final: area/wns/tns/slew"
report_design_area
report_wns
report_tns
report_worst_slack -max
report_worst_slack -min
report_check_types -violators -max_slew -max_capacitance
puts "P8POSTREP inst-after=[llength [$block getInsts]]"
mark reported

write_def $OUT_DIR/postrep_legal.def
write_db  $OUT_DIR/postrep_legal.odb
puts "P8POSTREP PASS out=$OUT_DIR"
flush stdout
exit 0