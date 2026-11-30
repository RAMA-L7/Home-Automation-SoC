# RUN-0033 Track C — CTS quality and clock-distribution analysis.
#
# Read-only analysis of the preserved 5B post-CTS database. Two questions:
#   1. Is -2.04 ns a real insertion-delay imbalance or a reporting artifact?
#      (report_clock_skew prints target latency as a negative *contribution*;
#       the underlying latencies must be read from report_clock_latency.)
#   2. What does the tree look like: buffer count, depth, fanout, sink mix and
#      the macro clock nets' physical spread.
#
# No modification: nothing is written except stdout and a small CSV.

source /mnt/d/Home-Automation-SoC/research/runs/RUN-0033-physical-bottleneck-2026-11-30/physical/physical_config.tcl

read_db $IN_DB/cts_unlegalized.odb
read_liberty $STD_LIB
read_liberty $MACRO_LIB
source $PLATFORM/setRC.tcl
read_sdc $SDC
set_propagated_clock [all_clocks]
estimate_parasitics -placement
flush stdout

set block [[[ord::get_db] getChip] getBlock]
set dbu [$block getDbUnitsPerMicron]

puts "\n===== CTS: IDENTIFY CLOCK NETS FROM SINK PINS ====="
# A net is a clock net if it drives a sequential CLK pin or a macro clk0/clk1.
array set clknet {}
foreach inst [$block getInsts] {
  foreach it [$inst getITerms] {
    set mt [$it getMTerm]
    set mn [$mt getName]
    if {$mn eq "CLK" || $mn eq "clk0" || $mn eq "clk1"} {
      set net [$it getNet]
      if {$net eq "NULL"} { continue }
      set nn [$net getName]
      if {![info exists clknet($nn)]} { set clknet($nn) 0 }
      incr clknet($nn)
    }
  }
}
puts "clock nets driving a CLK/clk0/clk1 pin: [array size clknet]"

array set bufcount {}
set clkbuf_total 0
set clock_sink_total 0
set macro_clk_sinks 0
set fh [open $OUT_DIR/clock_nets.csv w]
puts $fh "net,sinks,buffers,bbox_w_um,bbox_h_um,hpwl_um"
foreach nn [lsort [array names clknet]] {
  set net [$block findNet $nn]
  set sinks 0
  set bufs 0
  foreach it [$net getITerms] {
    set io [$it getIoType]
    if {$io ne "INPUT"} { continue }
    incr sinks
    set mt [$it getMTerm]
    set bn [[[$it getInst] getMaster] getName]
    if {[string match "*clkbuf*" $bn]} { incr bufs; incr clkbuf_total }
  }
  incr clock_sink_total $sinks
  set bb [$net getTermBBox]
  set w [expr {([$bb xMax] - [$bb xMin]) / double($dbu)}]
  set h [expr {([$bb yMax] - [$bb yMin]) / double($dbu)}]
  puts $fh [format "%s,%d,%d,%.1f,%.1f,%.1f" $nn $sinks $bufs $w $h [expr {$w + $h}]]
  if {$sinks > 20} {
    puts [format "  %-28s sinks=%-5d clkbufs=%-4d bbox=%.0f x %.0f um hpwl=%.0f" $nn $sinks $bufs $w $h [expr {$w + $h}]]
  }
}
close $fh
puts "total clock sinks $clock_sink_total   clkbuf instances on clock nets $clkbuf_total"

puts "\n===== CTS: CLOCK BUFFER MASTERS ON CLOCK NETS ====="
foreach inst [$block getInsts] {
  set m [[$inst getMaster] getName]
  if {![string match "*clkbuf*" $m]} { continue }
  if {![info exists bufcount($m)]} { set bufcount($m) 0 }
  incr bufcount($m)
}
foreach m [lsort [array names bufcount]] { puts [format "  %-34s %d" $m $bufcount($m)] }

puts "\n===== CTS: SKEW AND LATENCY ====="
report_clock_skew
report_clock_latency
flush stdout

puts "\n===== CTS: REGISTER CLOCK PIN SPREAD ====="
set reg_sinks 0
set macro0 0
set macro1 0
foreach inst [$block getInsts] {
  foreach it [$inst getITerms] {
    set mn [[$it getMTerm] getName]
    if {$mn eq "CLK"} { incr reg_sinks }
    if {$mn eq "clk0"} { incr macro0 }
    if {$mn eq "clk1"} { incr macro1 }
  }
}
puts "register CLK pins $reg_sinks   macro clk0 $macro0   macro clk1 $macro1"

puts "\n===== CTS: TIMING (placement parasitics, propagated clock) ====="
report_wns
report_tns
report_worst_slack -max
report_worst_slack -min
report_design_area
puts "CTS-ANALYSIS PASS"
flush stdout
exit 0
