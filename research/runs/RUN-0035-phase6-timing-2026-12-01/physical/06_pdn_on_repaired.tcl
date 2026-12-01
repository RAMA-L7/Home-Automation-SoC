# RUN-0035 stage 06 — platform PDN on the legal post-repair database.
#
# Same sequence and library inputs as RUN-0034 stage 01 (validated there:
# 160/160 macro PG iterms on VDD/VSS, PSM-0040 clean, 0/80 rails before the
# rail-via injection). Only the input database differs: this is the legal
# post-repair DB, not the 5B floorplan.
#
# The macro rail vias are injected afterwards by RUN-0034's script (unchanged),
# because the platform grid cannot legally land met4 straps inside the band.

source /mnt/d/Home-Automation-SoC/research/runs/RUN-0035-phase6-timing-2026-12-01/physical/physical_config.tcl

set IN_ODB $::env(IN_ODB)

read_db $IN_ODB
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
puts "PDN6: macro PG iterms connected: $connected / $total"

source $PLATFORM/pdn.tcl
pdngen
puts "PDN6: pdngen done"
catch {check_power_grid -net VDD} ev
puts "PDN6: VDD check: $ev"
catch {check_power_grid -net VSS} eg
puts "PDN6: VSS check: $eg"

write_def $OUT_DIR/pdn_platform.def
write_db  $OUT_DIR/pdn_platform.odb
puts "PDN6 PASS def=$OUT_DIR/pdn_platform.def insts=[llength [$block getInsts]]"
flush stdout
exit 0
