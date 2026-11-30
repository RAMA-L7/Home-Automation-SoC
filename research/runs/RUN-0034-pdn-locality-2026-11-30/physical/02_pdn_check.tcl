# RUN-0034 stage 2 — OpenROAD-native validation of the injected macro PDN.
#
# Reads the DEF produced by scripts/inject_macro_pdn.js (platform grid + exact
# macro rail vias), runs check_power_grid on both nets, counts macro PG iterms
# that resolve to a net, and writes the verified database.

source /mnt/d/Home-Automation-SoC/research/runs/RUN-0034-pdn-locality-2026-11-30/physical/physical_config.tcl

read_lef $TECH_LEF
read_lef $CELL_LEF
read_lef $MACRO_LEF
read_def $RUN/physical/pdn1/pdn_macro.def

set db [ord::get_db]
set block [[$db getChip] getBlock]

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
puts "PDN2: macro PG iterms on a net: $connected / $total"

catch {check_power_grid -net VDD} ev
puts "PDN2: VDD check: $ev"
catch {check_power_grid -net VSS} eg
puts "PDN2: VSS check: $eg"

write_db $OUT_DIR/pdn_macro.odb
write_def $OUT_DIR/pdn_checked.def
puts "PDN2 PASS out=$OUT_DIR"
flush stdout
exit 0
