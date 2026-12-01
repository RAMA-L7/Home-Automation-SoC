#!/bin/bash
LIBL=/mnt/d/tools/OpenROAD-flow-scripts/flow/platforms/sky130hd/lib/sky130_fd_sc_hd__tt_025C_1v80.lib
LEFL=/mnt/d/tools/OpenROAD-flow-scripts/flow/platforms/sky130hd/lef/sky130_fd_sc_hd_merged.lef
echo "lib exists: $(test -f "$LIBL" && echo yes || echo no)"
echo "lef exists: $(test -f "$LEFL" && echo yes || echo no)"
for c in probec_p_8 probe_p_8 buf_6; do
  echo "$c lib=$(grep -c "cell ($c)" "$LIBL") lef=$(grep -c "MACRO $c " "$LEFL")"
done
grep -A 12 "cell (probec_p_8)" "$LIBL" | head -16
