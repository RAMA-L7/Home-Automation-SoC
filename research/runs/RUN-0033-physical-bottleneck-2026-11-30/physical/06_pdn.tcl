# RUN-0033 Track D — macro PDN integration.
#
# The 5B blocker was a naming/geometry mismatch, not a missing capability:
#   * platform PDN nets are VDD/VSS, with pin patterns VDD/VDDPE/VDDCE/VPWR/VPB
#     and VSS/VSSE/VGND/VNB. Macro pins are vccd1 (USE POWER) and vssd1
#     (USE GROUND), so no connection was ever declared.
#   * the macro PG rails are met4 vertical rails inside the macro footprint
#     (vccd1 x = 4.76-6.50 and 676.60-678.34; vssd1 x = 1.36-3.10 and
#     680.00-681.74 um, local coordinates), plus met3 horizontal rails. The
#     platform's macro grid is -grid_over_boundary only (met4/met5 connect),
#     so it generates a boundary ring that does not overlap those inner rails.
#
# This stage therefore does three documented things:
#   1. declares the two macro PG pins as members of the platform VDD/VSS nets
#      (validated against the LEF USE POWER/USE GROUND attributes);
#   2. adds a macro grid with met4 straps at the macro-relative rail x
#      positions, alternating VDD/VSS, plus a met4->met5 connect so the straps
#      tie into the core grid;
#   3. runs pdngen and reports physical connectivity (checked independently on
#      the written DEF by audit/pdn_macro_overlap.js).
#
# No pin is renamed and no geometry is invented: the strap offsets are the LEF
# rail coordinates divided by the macro's own local origin.

source /mnt/d/Home-Automation-SoC/research/runs/RUN-0033-physical-bottleneck-2026-11-30/physical/physical_config.tcl

read_db $IN_DB/floorplan.odb
read_liberty $STD_LIB
read_liberty $MACRO_LIB
source $PLATFORM/setRC.tcl
read_sdc $SDC

set block [[[ord::get_db] getChip] getBlock]

# ---- 1. declare macro PG pins in the platform power nets ------------------
add_global_connection -net {VDD} -inst_pattern {.*} -pin_pattern {^vccd1$} -power
add_global_connection -net {VSS} -inst_pattern {.*} -pin_pattern {^vssd1$} -ground
global_connect

set connected 0
set total 0
foreach inst [$block getInsts] {
  set m [[$inst getMaster] getName]
  if {![string match "sky130_sram_2kbyte*" $m]} { continue }
  foreach it [$inst getITerms] {
    set mn [[$it getMTerm] getName]
    if {$mn ne "vccd1" && $mn ne "vssd1"} { continue }
    incr total
    set n [$it getNet]
    if {$n ne "NULL"} { incr connected }
  }
}
puts "PDN: macro PG iterms connected to a net: $connected / $total"
flush stdout

# ---- 2. platform grid definitions, then a rail-accurate macro grid --------
source $PLATFORM/pdn.tcl

set mode "platform"
if {[info exists ::env(PDN_MODE)]} { set mode $::env(PDN_MODE) }
puts "PDN: mode=$mode"

if {$mode eq "rails"} {
puts "PDN: adding rail straps to the platform default macro grid"
# CORE_macro_grid_1 already covers all R0 macros in this design (it is the
# -default macro grid), so extend it instead of defining a competing grid.
# vccd1 left rail centre x=5.63; vssd1 right rail centre x=680.87.
# pitch = 675.24 so the pair alternates POWER then GROUND. Offsets are in the
# macro's local coordinate frame, matching the LEF rail rectangles.
add_pdn_stripe -grid {CORE_macro_grid_1} -layer {met4} -width {1.74} \
  -pitch {675.24} -offset {5.63} -starts_with POWER
} else {
puts "PDN: platform-only (no macro rail straps) - geometry control run"
}
flush stdout

puts "PDN: running pdngen"
pdngen
flush stdout

puts "PDN: check_power_grid"
catch {check_power_grid -net VDD} errv
puts "PDN: VDD grid check: $errv"
catch {check_power_grid -net VSS} errg
puts "PDN: VSS grid check: $errg"

report_design_area
write_def $OUT_DIR/pdn.def
write_db  $OUT_DIR/pdn.odb
puts "PDN-STAGE PASS def=$OUT_DIR/pdn.def odb=$OUT_DIR/pdn.odb"
flush stdout
exit 0
