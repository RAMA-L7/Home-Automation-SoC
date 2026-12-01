# RUN-0036 diagnostic 8 — what did repair_design actually insert?
#
# The shorts probe found the flagged instances are all named like resizer
# buffers (wire*/load_slew*/max_cap*) but their master is
# sky130_fd_sc_hd__probec_p_8, a LEF-only probe cell with PG pins that extend
# outside the cell and no signal pins. This counts masters so the claim is
# measured, not inferred.

source /mnt/d/Home-Automation-SoC/research/runs/RUN-0036-phase7-2026-12-01/physical/physical_config.tcl

read_db $::env(IN_ODB)
set block [[[ord::get_db] getChip] getBlock]

array set hist {}
array set ins {}
foreach inst [$block getInsts] {
  set nm [$inst getName]
  set m  [[$inst getMaster] getName]
  if {[string match "wire*" $nm] || [string match "load_slew*" $nm] || [string match "max_cap*" $nm]} {
    incr ins($m)
  }
  incr hist($m)
}
puts "HIST inserted-cells-by-master:"
foreach m [lsort [array names ins]] { puts "HIST   $m $ins($m)" }
puts "HIST total-inst=[llength [$block getInsts]] total-inserted=[expr {[array size ins] ? 0 : 0}]"
set tot 0
foreach m [array names ins] { incr tot $ins($m) }
puts "HIST inserted-total=$tot"
puts "HIST PASS"
flush stdout
exit 0