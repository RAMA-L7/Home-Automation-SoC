# RUN-0032 stage 2b — same placed database, *as-shipped* macro Liberty.
#
# STA-only comparison so the derived-library deviation is measured rather than
# argued: identical DEF/parasitics, only the macro max_transition differs
# (0.04 as shipped vs 0.5 in the derived copy used by stages 2-4).

source /mnt/d/Home-Automation-SoC/research/runs/RUN-0032-macro-feasibility-2026-11-30/physical/physical_config.tcl

set SHIPPED_LIB /root/.volare/volare/sky130/versions/0fe599b2afb6708d281543108caf8310912f54af/sky130A/libs.ref/sky130_sram_macros/lib/sky130_sram_2kbyte_1rw1r_32x512_8_TT_1p8V_25C.lib

read_db $OUT_DIR/placed.odb
read_liberty $STD_LIB
read_liberty $SHIPPED_LIB
source $PLATFORM/setRC.tcl
read_sdc $SDC
estimate_parasitics -placement

puts "ASSHIPPED: design rules"
report_check_types -violators -max_slew -max_capacitance
report_wns
report_tns
puts "ASSHIPPED-STAGE PASS"
exit 0
