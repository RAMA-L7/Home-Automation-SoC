# RUN-0036 stage 7 (diagnostic) — why do the inserted buffers short to VDD/VSS?
#
# check_power_grid on the post-repair database reports PSM-0043 against new
# repair_design instances only. This probe compares a flagged instance's
# placement state against the original cells: orientation, row, and the geometry
# of its VDD/VGND PG pins versus the met1 continuous rails.
#
# Read-only diagnostic. No DB is written.

source /mnt/d/Home-Automation-SoC/research/runs/RUN-0036-phase7-2026-12-01/physical/physical_config.tcl

set IN_ODB $::env(IN_ODB)
read_db $IN_ODB

set db    [ord::get_db]
set chip  [$db getChip]
set block [$chip getBlock]
set tech  [$db getTech]

set m1 [$tech findLayer met1]

proc inst_report {block name} {
  set inst [$block findInst $name]
  if {$inst == "NULL"} { puts "SHORTS $name MISSING"; return }
  set bbox [$inst getBBox]
  set orient [$inst getOrient]
  set loc [$inst getLocation]
  puts "SHORTS $name master=[[$inst getMaster] getName] orient=$orient loc=$loc bbox=[$bbox xMin],[$bbox yMin],[$bbox xMax],[$bbox yMax] status=[$inst getPlacementStatus]"
  foreach it [$inst getITerms] {
    set mn [[$it getMTerm] getName]
    if {$mn ne "VPWR" && $mn ne "VGND" && $mn ne "vccd1" && $mn ne "vssd1"} { continue }
    set net [$it getNet]
    set nname "NULL"
    if {$net != "NULL"} { set nname [$net getName] }
    set pinbbox "n/a"
    catch { set pb [$it getBBox]; set pinbbox "[$pb xMin],[$pb yMin],[$pb xMax],[$pb yMax]" }
    puts "SHORTS   pin=$mn net=$nname pinbbox=$pinbbox"
  }
}

foreach n {load_slew20 load_slew13 wire60 wire443 max_cap4875} {
  inst_report $block $n
}

# A cell that the first placement created, for comparison.
set shown 0
foreach inst [$block getInsts] {
  set nm [$inst getName]
  if {[string match "wire*" $nm] || [string match "load_slew*" $nm] || [string match "max_cap*" $nm]} { continue }
  inst_report $block $nm
  incr shown
  if {$shown >= 2} break
}

# Rows: how many, and their y/orientation, to compare rail pitch with cell height.
set rows [$block getRows]
puts "SHORTS rows=[llength $rows]"
set i 0
foreach r $rows {
  puts "SHORTS row[$i] name=[$r getName] origin=[$r getOrigin] orient=[$r getOrient] site=[$r getSite] spacing=[$r getSpacing]"
  incr i
  if {$i >= 3} break
}
puts "SHORTS met1 pitch=[$m1 getPitchX],[$m1 getPitchY] offset=[$m1 getOffsetX],[$m1 getOffsetY]"
puts "SHORTS PASS"
flush stdout
exit 0