#!/usr/bin/env node
/*
 * RUN-0034 — connect macro PG rails to the core grid with same-net vias.
 *
 * Measured geometry that drives the design:
 *   - macro vccd1/vssd1 have met4 vertical rails inside the footprint
 *     (vccd1 left rail x 4.76..6.50, y 4.76..411.78; vssd1 left rail
 *      x 1.36..3.10, y 1.36..415.18, local um);
 *   - the platform core met4 grid is *clipped around macros* (only short
 *     segments in the 20 um channels), so no met4 strap can reach it inside the
 *     band, and any met4 strap collides with opposite-net core segments;
 *   - met5 horizontal stripes are continuous across the band (VDD at
 *     y = 38.08 + 27.2k, VSS at y = 24.48 + 27.2k) and are connected to the
 *     core grid outside the band.
 *
 * Therefore: add one M4M5_PR via at every crossing of a macro met4 rail with a
 * met5 stripe *of the same net*. No new straps, no same-layer geometry, no
 * net-blind via arrays (the 5C failure mode).
 *
 * Density fill (+ SHAPE DRCFILL) is removed: it is not connectivity and spans
 * both nets across the die, so it can short any added geometry. Re-adding fill
 * belongs after routing. The removal count is reported.
 *
 * Usage: node inject_macro_pdn.js <in.def> <out.def> [--json stats.json]
 */
'use strict';
const fs = require('fs');

const inFile = process.argv[2];
const outFile = process.argv[3];
const ji = process.argv.indexOf('--json');
const jsonOut = ji > 0 ? process.argv[ji + 1] : null;
if (!inFile || !outFile) {
  console.error('usage: node inject_macro_pdn.js <in.def> <out.def> [--json stats.json]');
  process.exit(2);
}

const DBU = 1000;
const text = fs.readFileSync(inFile, 'utf8');
const lines = text.split(/\r?\n/);

// ---- macros ---------------------------------------------------------------
const cs = lines.findIndex((l) => l.startsWith('COMPONENTS '));
const ce = lines.findIndex((l, i) => i > cs && l.startsWith('END COMPONENTS'));
const compRe = /^\s*-\s+(\S+)\s+(\S+)\s+\+\s+(?:SOURCE\s+\S+\s+\+\s+)?(PLACED|FIXED)\s+\(\s*(-?\d+)\s+(-?\d+)\s*\)\s+(\S+)/;
const macros = [];
for (let i = cs + 1; i < ce; i++) {
  const m = lines[i].match(compRe);
  if (m && m[2].includes('sky130_sram_2kbyte')) macros.push({ name: m[1], x: +m[4], y: +m[5], orient: m[6] });
}
if (macros.length !== 80) { console.error(`expected 80 macros, got ${macros.length}`); process.exit(1); }

// ---- remove density fill --------------------------------------------------
let fillRemoved = 0;
const filtered = [];
for (const l of lines) {
  if (l.includes('+ SHAPE DRCFILL')) { fillRemoved++; continue; }
  filtered.push(l);
}

// ---- met5 horizontal stripe centres per net -------------------------------
const met5 = { VDD: [], VSS: [] };
let cur = null;
for (const l of filtered) {
  const nm = l.match(/^\s*-\s+(VDD|VSS)\s+\(/);
  if (nm) cur = nm[1];
  if (!cur) continue;
  const m = l.match(/(?:NEW|\+\s+ROUTED)\s+met5\s+1600\s+\+\s+SHAPE\s+STRIPE\s+\(\s*(-?\d+)\s+(-?\d+)\s*\)\s+\(\s*(-?\d+)\s+(-?\d+)\s*\)/);
  if (m && m[2] === m[4]) met5[cur].push(+m[2]); // horizontal: same y
}
met5.VDD = [...new Set(met5.VDD)].sort((a, b) => a - b);
met5.VSS = [...new Set(met5.VSS)].sort((a, b) => a - b);
if (!met5.VDD.length || !met5.VSS.length) { console.error('no met5 stripes'); process.exit(1); }

// LEF met4 left rails (local um) and via names
const RAIL = {
  VDD: { pin: 'vccd1', x1: 4.76, y1: 4.76, x2: 6.5, y2: 411.78, cx: 5.63, via: 'M4M5_PR' },
  VSS: { pin: 'vssd1', x1: 1.36, y1: 1.36, x2: 3.1, y2: 415.18, cx: 2.23, via: 'M4M5_PR' },
};

const um = (v) => Math.round(v * DBU);
const add = { VDD: [], VSS: [] };
const stats = { macros: macros.length, fillRemoved, vias: { VDD: 0, VSS: 0 }, perMacro: [] };
const errors = [];

for (const mac of macros) {
  const row = { macro: mac.name, VDD: 0, VSS: 0 };
  for (const net of ['VDD', 'VSS']) {
    const r = RAIL[net];
    const vx = mac.x + um(r.cx);
    const y1 = mac.y + um(r.y1), y2 = mac.y + um(r.y2);
    let n = 0;
    for (const sy of met5[net]) {
      if (sy < y1 || sy > y2) continue;
      add[net].push(`      NEW met4 0 + SHAPE STRIPE ( ${vx} ${sy} ) ${r.via}`);
      n++; stats.vias[net]++; row[net]++;
    }
    if (!n) errors.push(`${mac.name} ${net}: no same-net met5 stripe inside rail y[${y1},${y2}]`);
  }
  stats.perMacro.push(row);
}
if (errors.length) { console.error('GEOMETRY VALIDATION FAILED:\n' + errors.slice(0, 8).join('\n')); process.exit(1); }

// ---- insert into net blocks ----------------------------------------------
const out = filtered.slice();
function insertIntoNet(net, newLines) {
  const start = out.findIndex((l) => l.match(new RegExp(`^\\s*-\\s+${net}\\s+\\(`)));
  if (start < 0) throw new Error(`net ${net} not found`);
  let end = start + 1;
  while (end < out.length && !/^\s*-\s+\S+\s+\(/.test(out[end]) && !out[end].startsWith('END SPECIALNETS')) end++;
  // The block's last line carries the routing statement's terminating ';'.
  // Insert before it so the new NEW items stay inside that statement.
  let at = end - 1;
  while (at > start && out[at].trim() === '') at--;
  if (!out[at].includes(';')) throw new Error(`net ${net}: no routing terminator`);
  out.splice(at, 0, ...newLines);
}
insertIntoNet('VSS', add.VSS);
insertIntoNet('VDD', add.VDD);

fs.writeFileSync(outFile, out.join('\n'));
const report = {
  input: inFile, output: outFile,
  macros: stats.macros,
  fillRemoved: stats.fillRemoved,
  vias: stats.vias,
  minViasPerMacroPerNet: Math.min(...stats.perMacro.map((r) => Math.min(r.VDD, r.VSS))),
  met5Stripes: { VDD: met5.VDD.length, VSS: met5.VSS.length },
  sample: stats.perMacro.slice(0, 3),
};
console.log(JSON.stringify(report, null, 2));
if (jsonOut) fs.writeFileSync(jsonOut, JSON.stringify({ ...report, perMacro: stats.perMacro }, null, 2));
