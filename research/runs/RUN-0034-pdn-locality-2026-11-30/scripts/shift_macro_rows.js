#!/usr/bin/env node
/*
 * RUN-0034 — split-band floorplan transform.
 *
 * Moves the top four macro rows (rows 4..7 of the 10x8 array) up by 1,308 um so
 * four rows sit at the bottom and four at the top of the same 7,300 x 5,000 um
 * die, leaving a contiguous 1,308 um standard-cell band in the middle.
 * Only COMPONENT placements of SRAM macros change; rows, die, pins and the
 * netlist are untouched.
 *
 * Usage: node shift_macro_rows.js <in.def> <out.def> [--dy 1308] [--rows 4]
 */
'use strict';
const fs = require('fs');
const inFile = process.argv[2];
const outFile = process.argv[3];
const arg = (name, dflt) => {
  const i = process.argv.indexOf(name);
  return i > 0 ? Number(process.argv[i + 1]) : dflt;
};
const DY = Math.round(arg('--dy', 1308) * 1000);
const ROWS = arg('--rows', 4);
if (!inFile || !outFile) { console.error('usage: node shift_macro_rows.js <in.def> <out.def> [--dy um] [--rows n]'); process.exit(2); }

const lines = fs.readFileSync(inFile, 'utf8').split(/\r?\n/);
const compRe = /^(\s*-\s+)(\S+)(\s+)(\S+)(\s+\+\s+(?:SOURCE\s+\S+\s+\+\s+)?(?:PLACED|FIXED)\s+\(\s*)(-?\d+)(\s+)(-?\d+)(\s*\)\s+)(\S+)(.*)$/;

const Y0 = 100000;      // first macro row origin (dbu)
const PITCH = 436540;   // macro row pitch (dbu)
let moved = 0;
const heights = [];
for (let i = 0; i < lines.length; i++) {
  const m = lines[i].match(compRe);
  if (!m || !m[4].includes('sky130_sram_2kbyte')) continue;
  const y = Number(m[8]);
  const row = Math.round((y - Y0) / PITCH);
  heights.push(row);
  if (row >= 4 && row < 8) {
    lines[i] = `${m[1]}${m[2]}${m[3]}${m[4]}${m[5]}${m[6]}${m[7]}${y + DY}${m[9]}${m[10]}${m[11]}`;
    moved++;
  }
}
fs.writeFileSync(outFile, lines.join('\n'));
const rowsSeen = [...new Set(heights)].sort((a, b) => a - b);
console.log(JSON.stringify({ input: inFile, output: outFile, macrosMoved: moved, dy_um: DY / 1000, macroRowsSeen: rowsSeen, maxRowAfter: Math.max(...rowsSeen) }, null, 2));
if (moved !== 40) { console.error(`expected to move 40 macros, moved ${moved}`); process.exit(1); }
