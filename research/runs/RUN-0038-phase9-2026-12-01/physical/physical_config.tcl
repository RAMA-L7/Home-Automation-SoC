# RUN-0038 — Phase 9 configuration: Candidate A (wider vertical macro channels).
#
# Restates RUN-0032 platform/netlist/SDC/library constants and asserts their
# hashes (so drift is impossible). Floorplan constants changed vs RUN-0032:
#   MACRO_PITCH_X 703.1 -> 723.1 (channel X 20 -> 40 um)
#   DIE_W 7300 -> 7431 (to fit the wider band; +1.8% area)
# Everything else (netlist, SDC, Liberty, PDK, macro) unchanged.

set ROOT      /mnt/d/Home-Automation-SoC
set R32       $ROOT/research/runs/RUN-0032-macro-feasibility-2026-11-30
set PLATFORM  /mnt/d/tools/OpenROAD-flow-scripts/flow/platforms/sky130hd
set PDK       /root/.volare/volare/sky130/versions/0fe599b2afb6708d281543108caf8310912f54af/sky130A

set RUN       $ROOT/research/runs/RUN-0038-phase9-2026-12-01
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

# Floorplan constants (Candidate A: wider vertical channels, 40 um).
set MACRO_W   683.1
set MACRO_H   416.54
set MACRO_PITCH_X 723.1
set MACRO_PITCH_Y 436.54
set GRID_COLS 10
set GRID_ROWS 8
set MACRO_X0  100
set MACRO_Y0  100
set DIE_W     7431
set DIE_H     5000
set CORE_MARGIN 10

set NETLIST_SHA 474922a079f21b1080c3a980bd90fa142ee8d94e9b1e19dcbb18b1b0aaba67bd
set SDC_SHA     ddd021c9c62751a3d881c1ea7d300f7f2aed3b91217301db87659631afbd3db7
set MACRO_LIB_SHA 0ecbaab921c7bbfe6e46b8bedd4df2a7eb1ffbd37692271a1291705be44bf13d

proc assert_sha {path want label} {
  set got [lindex [split [exec sha256sum $path] " "] 0]
  if {$got ne $want} {
    puts "RUN0038-FATAL $label sha mismatch: got=$got want=$want path=$path"
    flush stdout
    exit 1
  }
  puts "RUN0038 input-ok $label sha=$got"
}
assert_sha $NETLIST   $NETLIST_SHA   netlist
assert_sha $SDC       $SDC_SHA       sdc
assert_sha $MACRO_LIB $MACRO_LIB_SHA macro-lib

puts "RUN-0038 config: tag=$TAG out=$OUT_DIR"
flush stdout