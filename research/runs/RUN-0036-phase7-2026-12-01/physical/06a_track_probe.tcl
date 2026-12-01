# RUN-0036 — which accessor reports routing tracks in this build?
# `getTech getTracks` returns nothing here, so the stage-6 gate must use the
# block's track grids. This prints both, read-only.

source /mnt/d/Home-Automation-SoC/research/runs/RUN-0036-phase7-2026-12-01/physical/physical_config.tcl
read_db $::env(IN_ODB)

set db    [ord::get_db]
set block [[$db getChip] getBlock]
set tech  [$db getTech]

puts "TRACK tech-getTracks: [catch {llength [$tech getTracks]} e1] -> $e1"
puts "TRACK block-getTrackGrids: [catch {llength [$block getTrackGrids]} e2] -> $e2"
foreach tg [$block getTrackGrids] {
  set lay [$tg getLayer]
  set nx 0; set ny 0
  catch { set nx [llength [$tg getGridPatternX]] }
  catch { set ny [llength [$tg getGridPatternY]] }
  puts "TRACK grid layer=[$lay getName] x_patterns=$nx y_patterns=$ny"
}
puts "TRACK PASS"
flush stdout
exit 0
