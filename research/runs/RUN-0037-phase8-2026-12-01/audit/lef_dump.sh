#!/bin/bash
LEF=/root/.volare/volare/sky130/versions/0fe599b2afb6708d281543108caf8310912f54af/sky130A/libs.ref/sky130_sram_macros/lef/sky130_sram_2kbyte_1rw1r_32x512_8.lef
sed -n '1,45p' "$LEF" | tr -d '\r'
echo '=== layer histogram of all RECT lines'
tr -d '\r' < "$LEF" | grep -E "LAYER" | awk '{print $2}' | sort | uniq -c
echo '=== pins'
tr -d '\r' < "$LEF" | grep -E "^ *PIN " | head -8
