#!/bin/bash
LIBL=/mnt/d/tools/OpenROAD-flow-scripts/flow/platforms/sky130hd/lib/sky130_fd_sc_hd__tt_025C_1v80.lib
LEFL=/mnt/d/tools/OpenROAD-flow-scripts/flow/platforms/sky130hd/lef/sky130_fd_sc_hd_merged.lef
for c in probec_p_8 probe_p_8 buf_6; do
  echo "$c lib=$(grep -c "cell (sky130_fd_sc_hd__$c)" "$LIBL") lef=$(grep -c "MACRO sky130_fd_sc_hd__$c " "$LEFL")"
done
echo '--- lib entry for probec:'
awk '/cell \(sky130_fd_sc_hd__probec_p_8\)/,/^  }/' "$LIBL" | grep -E "cell|pin|direction|area|is_" | head -20
echo '--- lef entry for probec:'
awk '/MACRO sky130_fd_sc_hd__probec_p_8/,/END sky130_fd_sc_hd__probec_p_8/' "$LEFL" | grep -E "MACRO|SIZE|PIN|DIRECTION|USE|CLASS" | head -20
