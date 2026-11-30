# RUN-0033 stage 7 — CTS + legalization on a legal input database.
#
# 5B could not produce a legal post-CTS database because DPL was fed the raw
# post-repair DB (77,766 off-row / 54,723 inside-macro buffer sites). Track B
# showed a global re-placement pass legalizes that DB in 8 s. This stage runs
# CTS on the resulting legal DB and then re-legalizes, which should now be a
# local operation: CTS buffers are placed on legal sites by the clock builder.
#
# Same CTS options as 5B 04a so the tree is comparable.

source /mnt/d/Home-Automation-SoC/research/runs/RUN-0033-physical-bottleneck-2026-11-30/physical/physical_config.tcl

proc mark {tag} {
  puts "CTSLEGAL $tag t=[clock milliseconds]ms"
  flush stdout
}

mark "start"
read_db $RUN/physical/gp1/repaired_placed.odb
read_liberty $STD_LIB
read_liberty $MACRO_LIB
source $PLATFORM/setRC.tcl
read_sdc $SDC
estimate_parasitics -placement
mark "db-libs-parasitics"

clock_tree_synthesis \
  -buf_list {sky130_fd_sc_hd__clkbuf_2 sky130_fd_sc_hd__clkbuf_4 sky130_fd_sc_hd__clkbuf_8} \
  -root_buf sky130_fd_sc_hd__clkbuf_8 \
  -wire_unit 20 \
  -sink_clustering_enable
mark "cts-built"
repair_clock_nets
set_propagated_clock [all_clocks]
estimate_parasitics -placement
mark "clock-repaired"

report_clock_skew
report_design_area
report_wns
report_tns
mark "pre-legalize-reported"

catch {check_placement} err0
puts "CTSLEGAL legal-before: $err0"

detailed_placement
mark "dpl-done"
catch {check_placement -verbose} err1
puts "CTSLEGAL legal-after: $err1"
mark "check-done"

# Persist the legal database first. The post-legalize report_clock_skew was
# observed to SIGSEGV in this OpenROAD build (log: "Signal 11" right after the
# latency header), so artifacts must not depend on report success, and the
# post-legalize skew is deliberately not re-reported here.
write_def $OUT_DIR/cts_legal.def
write_db  $OUT_DIR/cts_legal.odb
mark "artifacts-written"

exit 0
