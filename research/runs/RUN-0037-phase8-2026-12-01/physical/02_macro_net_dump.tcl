# RUN-0037 diagnostic 2 — classify the nets that appear in the congestion report.
#
# The global-route congestion report names one net per overflow marker (6,607
# distinct nets). This writes the set of nets that touch a macro pin, with pin
# and fanout counts, so the markers can be attributed to macro access versus
# ordinary standard-cell nets. Read-only.

source /mnt/d/Home-Automation-SoC/research/runs/RUN-0036-phase7-2026-12-01/physical/physical_config.tcl
read_db $::env(IN_ODB)

set block [[[ord::get_db] getChip] getBlock]
set fh [open $RUN/audit/macro_nets.csv w]
puts $fh "net,macro_pins,fanout,bottom_edge_pins"
foreach net [$block getNets] {
  set sig [$net getSigType]
  if {$sig eq "POWER" || $sig eq "GROUND"} { continue }
  set mp 0
  set bp 0
  foreach it [$net getITerms] {
    set inst [$it getInst]
    if {![string match "sky130_sram_2kbyte*" [[$inst getMaster] getName]]} { continue }
    incr mp
    # A pin on the macro's bottom edge: its bbox yMin is within 2 um of the
    # instance origin y.
    set ib [$inst getBBox]
    set pb [$it getBBox]
    set dy [expr {[$pb yMin] - [$ib yMin]}]
    if {$dy < 2000} { incr bp }
  }
  if {$mp > 0} {
    set nm [$net getName]
    set nits [llength [$net getITerms]]
    puts $fh "$nm,$mp,$nits,$bp"
  }
}
close $fh
puts "P8NETS macro-nets written"
puts "P8NETS PASS"
flush stdout
exit 0
