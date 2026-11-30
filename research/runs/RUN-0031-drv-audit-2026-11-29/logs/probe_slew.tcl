# RUN-0031 probe — measure net slew vs. driver strength and macro fanout
#
# Reads the sky130_fd_sc_hd liberty and the SRAM macro liberty (same files the
# project STA gate uses), links drv_probe.v and reports, for every probe net,
#   * the slew at the driver output (sta::pin_slew if available), and
#   * every macro addr1[0] pin that violates the macro's 0.04 ns limit.
#
# No SDC: the probe measures slew propagation only, which does not need a clock.
# The input port transition is set explicitly so the numbers are comparable to
# the audit (0.01 ns is a fast, optimistic launch edge).
set top drv_probe
foreach var {STA_LIBERTY STA_NETLIST} {
  if {![info exists ::env($var)]} { error "missing env $var" }
}
foreach lib [split $::env(STA_LIBERTY) ";"] {
  set lib [string trim $lib]
  if {$lib eq ""} { continue }
  read_liberty $lib
}
read_verilog $::env(STA_NETLIST)
link_design $top
set_input_transition 0.01 [get_ports in_i]

puts "PROBE-LIBS=$::env(STA_LIBERTY)"
puts "PROBE-PINS=[llength [get_pins -hierarchical *addr1*]]"

proc slew_of {pin} {
  if {[catch {sta::pin_slew $pin} v]} { return "" }
  if {![string is double -strict $v]} { return "" }
  return $v
}

# Driver output slew for each (driver, fanout) net.
puts "\n===== driver output slew ====="
foreach drv {clkbuf_1 clkbuf_2 clkbuf_4 clkbuf_8 clkbuf_16 buf_16 inv_16} {
  set out X
  if {$drv eq "inv_16"} { set out Y };# inverters have a Y output
  foreach n {1 2 4 6 8 12 16 24 32} {
    set pin [get_pins b_${drv}_${n}/${out}]
    set s [slew_of $pin]
    if {$s eq ""} { set s "n/a" } else { set s [format "%.4f" $s] }
    puts "PROBE-SLEW drv=$drv fanout=$n slew=$s"
  }
}

# Violating macro pins, if any remain at the chosen fanouts.
puts "\n===== macro pin transition violations ====="
report_check_types -violators -max_slew
puts "\n===== macro pin capacitance violations ====="
report_check_types -violators -max_capacitance

# Control experiment: measure the slew actually arriving at a din0 pin, which
# declares no max_transition. A clock on clk makes din0 a setup endpoint, so
# report_checks prints the slew at the pin.
puts "\n===== din0 slew control experiment ====="
create_clock -name clk -period 10 [get_ports clk]
set_input_delay 0 [get_ports in_i] -clock clk
foreach drv {clkbuf_1 clkbuf_16} {
  report_checks -path_delay max -to [get_pins dm_${drv}_0/din0] \
    -fields {slew cap fanout} -digits 4
}
puts "PROBE-DONE"
exit 0
