# RUN-0032 physical configuration — real sky130 SRAM macro, current netlist.
#
# This is a *new*, self-contained flow for the 50 MHz netlist
# (build/sta/has_soc_gate.v, 80 sky130_sram_2kbyte_1rw1r_32x512_8 instances).
# It does not modify physical/ or any published flow. Every path is absolute
# for execution inside WSL.
#
# Key differences from physical/config/physical_config.tcl:
#   * input netlist is the RUN-0030 mapped netlist, not the 2026-11-25 archive;
#   * the macro LEF is the real PDK abstract, not a generated placeholder;
#   * the SRAM Liberty is a documented derived copy (0.04 -> 0.5 ns, see
#     reports/MACRO_ELECTRICAL_FEASIBILITY_2026-11-30.md), used only here.

set ROOT      /mnt/d/Home-Automation-SoC
set RUN       $ROOT/research/runs/RUN-0032-macro-feasibility-2026-11-30
set PLATFORM  /mnt/d/tools/OpenROAD-flow-scripts/flow/platforms/sky130hd
set PDK       /root/.volare/volare/sky130/versions/0fe599b2afb6708d281543108caf8310912f54af/sky130A

set NETLIST   $ROOT/build/sta/has_soc_gate.v
set SDC       $ROOT/physical/config/physical_constraints.sdc

set TECH_LEF  $PLATFORM/lef/sky130_fd_sc_hd.tlef
set CELL_LEF  $PLATFORM/lef/sky130_fd_sc_hd_merged.lef
set STD_LIB   $PLATFORM/lib/sky130_fd_sc_hd__tt_025C_1v80.lib
set MACRO_LEF $PDK/libs.ref/sky130_sram_macros/lef/sky130_sram_2kbyte_1rw1r_32x512_8.lef
set MACRO_LIB $RUN/lib/sky130_sram_2kbyte_1rw1r_32x512_8_TT_1p8V_25C_derived.lib
set MACRO_GDS $PDK/libs.ref/sky130_sram_macros/gds/sky130_sram_2kbyte_1rw1r_32x512_8.gds

set TAG       $::env(PHYS_TAG)
set OUT_DIR   $RUN/physical/$TAG
file mkdir $OUT_DIR

# Floorplan: 10 x 8 macro grid in a bottom band, standard cells above it.
#   macro 683.1 x 416.54 um; 20 um routing channels.
set MACRO_W   683.1
set MACRO_H   416.54
set MACRO_PITCH_X 703.1
set MACRO_PITCH_Y 436.54
set GRID_COLS 10
set GRID_ROWS 8
set MACRO_X0  100
set MACRO_Y0  100
set DIE_W     7300
set DIE_H     5000
set CORE_MARGIN 10

# Derived artifact provenance (checked by the floorplan stage).
set MACRO_LIB_SHA_SOURCE 8656384775f5e10b44bed97b7193dd3188ce8cd60b7c8e02a5a4ad9e35ed03ba
set MACRO_LIB_SHA_DERIVED 0ecbaab921c7bbfe6e46b8bedd4df2a7eb1ffbd37692271a1291705be44bf13d
