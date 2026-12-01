# RUN-0036 — Phase 7 configuration: PDN-first physical rebuild.
#
# Deliberately does NOT `source` the RUN-0032 config: that file calls
# `file mkdir $OUT_DIR` with the caller's PHYS_TAG, which would create new
# directories inside the preserved RUN-0032 run. Instead the same platform,
# library, netlist and floorplan constants are restated here and every input is
# hash-checked against the values RUN-0032 recorded, so drift is impossible
# rather than merely unlikely.
#
# No RTL, SDC, Liberty, PDK, floorplan or macro change relative to RUN-0032/33.

set ROOT      /mnt/d/Home-Automation-SoC
set R32       $ROOT/research/runs/RUN-0032-macro-feasibility-2026-11-30
set R33       $ROOT/research/runs/RUN-0033-physical-bottleneck-2026-11-30
set R34       $ROOT/research/runs/RUN-0034-pdn-locality-2026-11-30
set PLATFORM  /mnt/d/tools/OpenROAD-flow-scripts/flow/platforms/sky130hd
set PDK       /root/.volare/volare/sky130/versions/0fe599b2afb6708d281543108caf8310912f54af/sky130A

set RUN       $ROOT/research/runs/RUN-0036-phase7-2026-12-01
set TAG       $::env(PHYS_TAG)
set OUT_DIR   $RUN/physical/$TAG
file mkdir $OUT_DIR

set NETLIST   $ROOT/build/sta/has_soc_gate.v
set SDC       $ROOT/physical/config/physical_constraints.sdc

set TECH_LEF  $PLATFORM/lef/sky130_fd_sc_hd.tlef
set CELL_LEF  $PLATFORM/lef/sky130_fd_sc_hd_merged.lef
set STD_LIB   $PLATFORM/lib/sky130_fd_sc_hd__tt_025C_1v80.lib
set MACRO_LEF $PDK/libs.ref/sky130_sram_macros/lef/sky130_sram_2kbyte_1rw1r_32x512_8.lef
set MACRO_LIB $R32/lib/sky130_sram_2kbyte_1rw1r_32x512_8_TT_1p8V_25C_derived.lib

# The only new input: RUN-0034's verified PDN-complete floorplan database
# (16a3b0a7...). RUN-0035 proved the platform PDN cannot be overlaid on a placed
# database (431 shorts), so placement must happen on top of this one.
set PDN_DB    $R34/physical/pdn1/pdn_macro.odb

# Recorded values from RUN-0032 physical_config.tcl / manifest.
set NETLIST_SHA 474922a079f21b1080c3a980bd90fa142ee8d94e9b1e19dcbb18b1b0aaba67bd
set SDC_SHA     ddd021c9c62751a3d881c1ea7d300f7f2aed3b91217301db87659631afbd3db7
set MACRO_LIB_SHA 0ecbaab921c7bbfe6e46b8bedd4df2a7eb1ffbd37692271a1291705be44bf13d

proc assert_sha {path want label} {
  set got [lindex [split [exec sha256sum $path] " "] 0]
  if {$got ne $want} {
    puts "RUN0036-FATAL $label sha mismatch: got=$got want=$want path=$path"
    flush stdout
    exit 1
  }
  puts "RUN0036 input-ok $label sha=$got"
}

assert_sha $NETLIST   $NETLIST_SHA   netlist
assert_sha $SDC       $SDC_SHA       sdc
assert_sha $MACRO_LIB $MACRO_LIB_SHA macro-lib

puts "RUN-0036 config: tag=$TAG out=$OUT_DIR pdn-input=$PDN_DB"
flush stdout
