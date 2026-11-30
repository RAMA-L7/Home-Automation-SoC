#!/usr/bin/env node
/*
 * RUN-0033 Track B — where do the post-repair cells sit?
 *
 * For each DEF component, compare its y against the DEF ROW origin y values and
 * test whether its site falls inside a placed macro rectangle. Aggregate per
 * y-row occupancy against the row's site count. This distinguishes the possible
 * legalizer failure modes:
 *   - cells off any row origin (site-alignment work),
 *   - rows overcrowded beyond their site capacity,
 *   - cells inside macro blockages (no legal site nearby).
 *
 * Usage: node row_capacity.js <file.def> [--json out.json]
 */
'use strict';
const fs = require('fs');

const file = process.argv[2];
const ji = process.argv.indexOf('--json');
const jsonOut = ji > 0 ? process.argv[ji + 1] : null;
if (!file) { console.error('usage: node row_capacity.js <file.def> [--json out.json]'); process.exit(2); }

const text = fs.readFileSync(file, 'utf8');
const uni = text.match(/UNITS DISTANCE MICRONS (\d+)/);
const dbu = uni ? +uni[1] : 1000;

// ---- rows -----------------------------------------------------------------
const rows = new Map(); // y -> {sites, x0, orient}
const rowRe = /^ROW\s+(\S+)\s+\S+\s+(-?\d+)\s+(-?\d+)\s+(\S+)\s+DO\s+(\d+)\s+BY\s+1\s+STEP\s+(\d+)/;
for (const line of text.split(/\r?\n/)) {
  const m = line.match(rowRe);
  if (!m) continue;
  const y = +m[3];
  rows.set(y, { sites: +m[5], x0: +m[2], step: +m[6] });
}

// ---- macros (FIRM blocks) -------------------------------------------------
const compStart = text.indexOf('\nCOMPONENTS ');
const compEnd = text.indexOf('\nEND COMPONENTS', compStart);
const comp = text.slice(compStart + 1, compEnd);
const compRe = /^\s*-\s+(\S+)\s+(\S+)\s+\+\s+(?:SOURCE\s+\S+\s+\+\s+)?(PLACED|FIXED)\s+\(\s*(-?\d+)\s+(-?\d+)\s*\)\s+(\S+)/;

const cells = [];
const macros = [];
for (const line of comp.split(/\r?\n/)) {
  const m = line.match(compRe);
  if (!m) continue;
  const [, name, master, status, x, y] = m;
  const rec = { name, master, status, x: +x, y: +y };
  (master.includes('sky130_sram') ? macros : cells).push(rec);
}

// macro rectangles from LEF sizes (683.1 x 416.54 um), all placed R0
const MW = 683.1 * dbu, MH = 416.54 * dbu;
const inMacro = (c) => macros.some((m) => c.x >= m.x && c.x < m.x + MW && c.y >= m.y && c.y < m.y + MH);

let offRow = 0, insideMacro = 0, orphanRow = 0;
const perRow = new Map();
for (const c of cells) {
  if (!rows.has(c.y)) offRow++;
  const r = rows.get(c.y);
  if (r) {
    const per = perRow.get(c.y) || { count: 0, sites: r.sites };
    per.count++;
    perRow.set(c.y, per);
  }
  if (inMacro(c)) insideMacro++;
}

const overfull = [...perRow.entries()].filter(([, v]) => v.count > v.sites);
const maxOcc = [...perRow.entries()].sort((a, b) => b[1].count - a[1].count).slice(0, 5)
  .map(([y, v]) => ({ yUm: +(y / dbu).toFixed(2), count: v.count, sites: v.sites }));

const out = {
  file,
  dbu,
  cellCount: cells.length,
  macroCount: macros.length,
  rowCount: rows.size,
  cellsOffRowOrigin: offRow,
  cellsInsideMacroRect: insideMacro,
  overfullRows: overfull.length,
  maxOccupancyRows: maxOcc,
  occupancy: {
    meanCellsPerRow: +(cells.length / rows.size).toFixed(2),
    meanSitesPerRow: +( [...rows.values()].reduce((a, r) => a + r.sites, 0) / rows.size).toFixed(0),
  },
  macroYRangeUm: macros.length ? [(Math.min(...macros.map((m) => m.y)) / dbu).toFixed(1), ((Math.max(...macros.map((m) => m.y)) + MH) / dbu).toFixed(1)] : null,
  macroXRangeUm: macros.length ? [(Math.min(...macros.map((m) => m.x)) / dbu).toFixed(1), ((Math.max(...macros.map((m) => m.x)) + MW) / dbu).toFixed(1)] : null,
};
console.log(JSON.stringify(out, null, 2));
if (jsonOut) fs.writeFileSync(jsonOut, JSON.stringify(out, null, 2));
