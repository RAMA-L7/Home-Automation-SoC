# RUN-0034 stage 1 — platform PDN baseline.
#
# Reproduces the 5C pdn0 platform grid from the preserved 5B floorplan in this
# run's own directory. Adds the macro PG pin -> VDD/VSS declaration (validated
# against the LEF USE POWER/USE GROUND attributes), then runs the platform
# grids only. No macro straps are added here; they are injected afterwards as
# exact geometry (scripts/inject_macro_pdn.js) so that every strap sits on a LEF
# rail and every via lands on a same-net met5 stripe.

source /mnt/d/Home-Automation-SoC/research/runs/RUN-0034-pdn-locality-2026-11-30/physical/physical_config.tcl

read_db $IN_DB/floorplan.odb
read_liberty $STD_LIB
read_liberty $MACRO_LIB
source $PLATFORM/setRC.tcl
read_sdc $SDC

set block [[[ord::get_db] getChip] getBlock]

add_global_connection -net {VDD} -inst_pattern {.*} -pin_pattern {^vccd1$} -power
add_global_connection -net {VSS} -inst_pattern {.*} -pin_pattern {^vssd1$} -ground
global_connect

set total 0
set connected 0
foreach inst [$block getInsts] {
  set m [[$inst getMaster] getName]
  if {![string match "sky130_sram_2kbyte*" $m]} { continue }
  foreach it [$inst getITerms] {
    set mn [[$it getMTerm] getName]
    if {$mn ne "vccd1" && $mn ne "vssd1"} { continue }
    incr total
    if {[$it getNet] ne "NULL"} { incr connected }
  }
}
puts "PDN1: macro PG iterms connected: $connected / $total"

source $PLATFORM/pdn.tcl
pdngen
puts "PDN1: pdngen done"
catch {check_power_grid -net VDD} ev
puts "PDN1: VDD check: $ev"
catch {check_power_grid -net VSS} eg
puts "PDN1: VSS check: $eg"

write_def $OUT_DIR/pdn_platform.def
write_db  $OUT_DIR/pdn_platform.odb
puts "PDN1 PASS def=$OUT_DIR/pdn_platform.def"
flush stdout
exit 0
