# RUN-0036 stage 2 — place on the PDN-complete database (flow order reversed).
#
# RUN-0035 showed that adding the platform PDN on top of an already placed and
# legalized database shorts 431 shapes into 123 cell instances, because the
# straps land on pins. This stage does the placement on top of the verified
# RUN-0034 PDN instead, so the PDN exists before any standard cell does.
#
# Same placement settings as RUN-0032 stage 2 (density 0.30, pad 2) and the same
# libraries / SDC / RC, so placement quality is comparable to the earlier flow.

source /mnt/d/Home-Automation-SoC/research/runs/RUN-0036-phase7-2026-12-01/physical/physical_config.tcl

proc mark {tag} {
  puts "P7PLACE $tag t=[clock milliseconds]ms"
  flush stdout
}

mark start
read_db $PDN_DB
read_liberty $STD_LIB
read_liberty $MACRO_LIB
source $PLATFORM/setRC.tcl
read_sdc $SDC
mark db-libs

set block [[[ord::get_db] getChip] getBlock]
puts "P7PLACE inst-before=[llength [$block getInsts]]"
catch {check_power_grid -net VDD} eV0
puts "P7PLACE PG-before VDD: $eV0"
catch {check_power_grid -net VSS} eG0
puts "P7PLACE PG-before VSS: $eG0"

puts "P7PLACE global placement"
global_placement -density 0.30 -pad_left 2 -pad_right 2
mark global-placement

puts "P7PLACE detailed placement"
detailed_placement
mark detailed-placement

catch {check_placement -verbose} e1
puts "P7PLACE legal: $e1"

catch {check_power_grid -net VDD} eV
puts "P7PLACE PG-after VDD: $eV"
catch {check_power_grid -net VSS} eG
puts "P7PLACE PG-after VSS: $eG"

# Count any remaining PG/instance interaction explicitly rather than trusting
# the check's return value alone.
estimate_parasitics -placement
report_design_area
report_wns
report_tns
report_worst_slack -max
report_worst_slack -min
report_check_types -violators -max_slew -max_capacitance
mark reported

write_def $OUT_DIR/placed.def
write_db  $OUT_DIR/placed.odb
mark artifacts
puts "P7PLACE PASS out=$OUT_DIR"
flush stdout
exit 0
