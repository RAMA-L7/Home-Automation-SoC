#!/bin/bash
LEF=/root/.volare/volare/sky130/versions/0fe599b2afb6708d281543108caf8310912f54af/sky130A/libs.ref/sky130_sram_macros/lef/sky130_sram_2kbyte_1rw1r_32x512_8.lef
echo "LEF: $LEF"
grep -nE "^MACRO|^  SIZE|^  CLASS|^  ORIGIN|^  FOREIGN" "$LEF" | head -10
echo '--- OBS layers'
awk '/^  OBS/,/^  END/' "$LEF" | grep -E "LAYER|RECT" | awk '{print $1, $2}' | sort | uniq -c | head -20
echo '--- pin names and layers'
grep -nE "^  PIN " "$LEF" | head -12
awk '/^  PIN addr0\[0\]/,/^  END addr0\[0\]/' "$LEF" | grep -E "LAYER|RECT|DIRECTION|PORT" | head -10
awk '/^  PIN dout0\[0\]/,/^  END dout0\[0\]/' "$LEF" | grep -E "LAYER|RECT|DIRECTION|PORT" | head -10
awk '/^  PIN clk0/,/^  END clk0/' "$LEF" | grep -E "LAYER|RECT|DIRECTION|PORT" | head -10
