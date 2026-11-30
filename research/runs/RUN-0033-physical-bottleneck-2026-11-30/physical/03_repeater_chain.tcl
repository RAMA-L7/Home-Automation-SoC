# RUN-0033 Track A — distributed repeater-chain experiment.
#
# The load-end repeater experiment (02) changed nothing, so the 29.89 ns worst
# case is the driver-side wire, not the last hop. This experiment measures how
# many distributed repeaters a ~6.7-7.1 mm macro address path actually needs.
#
# Four pins with near-identical driver distance are rebuilt as private chains
# with K = 4, 8, 16, 32 stages, evenly spaced along the straight driver->pin
# line. Each stage is a buf_8; the first stage's input is the original net (at
# the driver), the last stage drives the macro pin. The rest of the design, the
# libraries, parasitics mode and SDC are unchanged, so the only variable is K.
#
# A report_check_types table is emitted after EACH chain so the slew can be
# attributed to a stage count. This is an experiment, not a flow: it rewires 4
# of 4,720 macro pins and writes only into RUN-0033.

source /mnt/d/Home-Automation-SoC/research/runs/RUN-0033-physical-bottleneck-2026-11-30/physical/physical_config.tcl

read_db $IN_DB/repaired.odb
read_liberty $STD_LIB
read_liberty $MACRO_LIB
source $PLATFORM/setRC.tcl
read_sdc $SDC
estimate_parasitics -placement

set db [ord::get_db]
set block [[$db getChip] getBlock]
set dbu [$block getDbUnitsPerMicron]
set master [$db findMaster sky130_fd_sc_hd__buf_8]
set site 460

# tag, instance, pin, K  -- four worst measured pins, distances 7130/7104/6693/6668 um
set experiments [list \
  [list CH0 "sram_inst.g_bank[0].u_macro"  "addr1[8]" 4] \
  [list CH1 "sram_inst.g_bank[0].u_macro"  "addr1[7]" 8] \
  [list CH2 "sram_inst.g_bank[19].u_macro" "addr1[8]" 16] \
  [list CH3 "sram_inst.g_bank[19].u_macro" "addr1[7]" 32] ]

# DEF-escaped names (\[ \]) do not resolve through findInst, so build a lookup
# keyed on the unescaped name once.
array set instmap {}
foreach i [$block getInsts] {
  set m [[$i getMaster] getName]
  if {![string match "sky130_sram_2kbyte*" $m]} { continue }
  set instmap([string map {\\ ""} [$i getName]]) $i
}

puts "\n===== BASELINE (before chains) ====="
report_check_types -violators -max_slew
flush stdout

foreach e $experiments {
  lassign $e tag iname pinname k

  if {![info exists instmap($iname)]} { puts "CHAIN $tag ERROR no macro $iname"; exit 1 }
  set inst $instmap($iname)
  set it ""
  foreach cit [$inst getITerms] {
    set mt [$cit getMTerm]
    if {[$mt getName] eq $pinname} { set it $cit; break }
  }
  if {$it eq ""} { puts "CHAIN $tag ERROR pin $pinname not found on $iname"; exit 1 }
  set net [$it getNet]
  puts "CHAIN $tag pin=$pinname net=[$net getName]"

  set drv ""
  foreach nit [$net getITerms] {
    if {[$nit getIoType] eq "OUTPUT"} { set drv $nit; break }
  }
  set dbb [$drv getBBox]
  set dx [expr {([$dbb xMin] + [$dbb xMax]) / 2}]
  set dy [expr {([$dbb yMin] + [$dbb yMax]) / 2}]
  set bb [$it getBBox]
  set px [expr {([$bb xMin] + [$bb xMax]) / 2}]
  set py [expr {([$bb yMin] + [$bb yMax]) / 2}]
  set dist [expr {sqrt(pow($px - $dx, 2) + pow($py - $dy, 2))}]
  puts "CHAIN $tag $iname/$pinname K=$k dist=[format %.1f [expr {$dist / double($dbu)}]]um"
  flush stdout

  $it disconnect
  set inset $net
  for {set i 1} {$i <= $k} {incr i} {
    set frac [expr {double($i) / double($k)}]
    set bx [expr {int(($dx + ($px - $dx) * $frac) / double($site)) * $site + $site / 2}]
    set by [expr {int(($dy + ($py - $dy) * $frac) / double($site)) * $site + $site / 2}]
    set buf [odb::dbInst_create $block $master "chain_${tag}_$i"]
    $buf setLocation $bx $by
    $buf setPlacementStatus PLACED
    set ain [$buf findITerm A]
    set xout [$buf findITerm X]
    $ain connect $inset
    set onet [odb::dbNet_create $block "chain_net_${tag}_$i"]
    $xout connect $onet
    set inset $onet
  }
  $it connect $inset
  puts "CHAIN $tag built $k stages, stage length [format %.1f [expr {$dist / double($dbu) / $k}]]um"
  flush stdout

  estimate_parasitics -placement
  puts "\n===== CHAIN REPORT tag=$tag k=$k ====="
  report_check_types -violators -max_slew
  report_wns
  report_tns
  flush stdout
}

puts "CHAIN-EXPERIMENT PASS"
flush stdout
exit 0
