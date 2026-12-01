# RUN-0036 stage 1 — probe the RUN-0034 PDN-complete input database.
#
# Before a single placement run, establish exactly what this database contains:
# instance/standard-cell counts, placement rows, existing placement, block
# obstructions (the PDN straps must be obstructions or cells will land on them),
# special nets, and macro PG connectivity. Writes a JSON audit, no DB change.

source /mnt/d/Home-Automation-SoC/research/runs/RUN-0036-phase7-2026-12-01/physical/physical_config.tcl

read_db $PDN_DB

set db    [ord::get_db]
set chip  [$db getChip]
set block [$chip getBlock]

set n_inst 0
set n_std 0
set n_macro 0
set n_placed_std 0
set n_unplaced 0
foreach inst [$block getInsts] {
  incr n_inst
  set mname [[$inst getMaster] getName]
  set placed [$inst isPlaced]
  if {[string match "sky130_sram_2kbyte*" $mname]} {
    incr n_macro
  } elseif {[string match "sky130_fd_sc_hd__*" $mname]} {
    incr n_std
    if {$placed} { incr n_placed_std }
  } else {
    puts "PROBE odd-master $mname"
  }
  if {!$placed} { incr n_unplaced }
}

set rows [$block getRows]
set obsts [$block getObstructions]
set snets {}
set n_pg_net 0
foreach net [$block getNets] {
  if {[$net isSpecial]} { lappend snets [$net getName] }
  set st [$net getSigType]
  if {$st eq "POWER" || $st eq "GROUND"} { incr n_pg_net }
}

# Macro PG connectivity: the property RUN-0034 verified, re-checked here.
set pg_total 0
set pg_connected 0
foreach inst [$block getInsts] {
  if {![string match "sky130_sram_2kbyte*" [[$inst getMaster] getName]]} { continue }
  foreach it [$inst getITerms] {
    set mn [[$it getMTerm] getName]
    if {$mn ne "vccd1" && $mn ne "vssd1"} { continue }
    incr pg_total
    if {[$it getNet] ne "NULL"} { incr pg_connected }
  }
}

set bounds [$block getDieArea]
puts "PROBE inst=$n_inst std=$n_std macro=$n_macro placed_std=$n_placed_std unplaced=$n_unplaced"
puts "PROBE rows=[llength $rows] obstructions=[llength $obsts] special_nets=[llength $snets] pg_nets=$n_pg_net names={$snets}"
puts "PROBE macro_pg=$pg_connected/$pg_total"
puts "PROBE die=[$bounds xMin] [$bounds yMin] [$bounds xMax] [$bounds yMax]"

catch {check_placement -verbose} e
puts "PROBE check_placement: $e"
catch {check_power_grid -net VDD} eV
puts "PROBE VDD: $eV"
catch {check_power_grid -net VSS} eG
puts "PROBE VSS: $eG"

write_def $OUT_DIR/probe.def
puts "PROBE PASS out=$OUT_DIR/probe.def"
flush stdout
exit 0
