foreach lib [split $::env(STA_LIBERTY) ";"] { read_liberty $lib }
read_verilog $::env(STA_NETLIST)
link_design has_soc
read_sdc $::env(STA_SDC)
report_checks -path_delay max -path_group sys_clk -group_path_count 1 \
  -endpoint_path_count 1 -digits 4 -fields {slew cap fanout input_pins}
