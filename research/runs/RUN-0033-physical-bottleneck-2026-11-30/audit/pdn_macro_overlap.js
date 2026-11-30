#!/usr/bin/env node
/*
 * RUN-0033 Track D — independent geometric check of macro PG connectivity.
 *
 * Reads a DEF written after pdngen and answers, per macro and per PG pin,
 * whether any VDD/VSS shape on met4/met5 actually overlaps the LEF pin rail.
 * This is deliberately independent of the odb connectivity model: after
 * add_global_connection every PG iterm *logically* has a net, so odb alone
 * cannot distinguish "declared" from "physically strapped".
 *
 * Pin rails are the LEF rectangles of sky130_sram_2kbyte_1rw1r_32x512_8,
 * local coordinates in um:
 *   vccd1 met4 (4.76 4.76)-(6.50 411.78) and (676.60 4.76)-(678.34 411.78)
 *   vssd1 met4 (1.36 1.36)-(3.10 415.18) and (680.00 1.36)-(681.74 415.18)
 *   vssd1 met3 (1.36 1.36)-(681.74 3.10) and (1.36 413.44)-(681.74 415.18)
 *   vccd1 met3 (4.76 410.04)-(678.34 411.78) and (4.76 4.76)-(678.34 6.50)
 * All macros in this flow are R0, so global = origin + local.
 *
 * Usage: node pdn_macro_overlap.js <pdn.def> [--json out.json]
 */
'use strict';
const fs = require('fs');

const file = process.argv[2];
const ji = process.argv.indexOf('--json');
const jsonOut = ji > 0 ? process.argv[ji + 1] : null;
if (!file) { console.error('usage: node pdn_macro_overlap.js <pdn.def> [--json out.json]'); process.exit(2); }

const text = fs.readFileSync(file, 'utf8');
const dbu = +(text.match(/UNITS DISTANCE MICRONS (\d+)/) || [0, 1000])[1];

const PINS = {
  vccd1: {
    net: 'VDD',
    rects: [
      ['met4', 4.76, 4.76, 6.5, 411.78],
      ['met4', 676.6, 4.76, 678.34, 411.78],
      ['met3', 4.76, 410.04, 678.34, 411.78],
      ['met3', 4.76, 4.76, 678.34, 6.5],
    ],
  },
  vssd1: {
    net: 'VSS',
    rects: [
      ['met4', 1.36, 1.36, 3.1, 415.18],
      ['met4', 680.0, 1.36, 681.74, 415.18],
      ['met3', 1.36, 1.36, 681.74, 3.1],
      ['met3', 1.36, 413.44, 681.74, 415.18],
    ],
  },
};

// ---- macros ---------------------------------------------------------------
const cs = text.indexOf('\nCOMPONENTS ');
const ce = text.indexOf('\nEND COMPONENTS', cs);
const comp = text.slice(cs + 1, ce);
const compRe = /^\s*-\s+(\S+)\s+(\S+)\s+\+\s+(?:SOURCE\s+\S+\s+\+\s+)?(PLACED|FIXED)\s+\(\s*(-?\d+)\s+(-?\d+)\s*\)\s+(\S+)/;
const macros = [];
for (const line of comp.split(/\r?\n/)) {
  const m = line.match(compRe);
  if (m && m[2].includes('sky130_sram')) macros.push({ name: m[1], x: +m[4], y: +m[5] });
}

// ---- special-net shapes --------------------------------------------------
const ss = text.indexOf('\nSPECIALNETS ');
let shapes = []; // {net, layer, x1,y1,x2,y2}
if (ss >= 0) {
  const se = text.indexOf('\nEND SPECIALNETS', ss);
  const spec = text.slice(ss + 1, se);
  let cur = null;
  const segRe = /(met[1-5])\s+(\d+)\s+(?:\+ SHAPE \w+\s+)?((?:\(\s*-?\d+\s+-?\d+\s*\)\s*)+)/g;
  for (const line of spec.split(/\r?\n/)) {
    const nm = line.match(/^\s*-\s+(\S+)\s+\(/);
    if (nm) cur = nm[1];
    let m;
    while ((m = segRe.exec(line))) {
      const layer = m[1];
      const w = +m[2];
      if (w === 0) continue; // via placement row, not a stripe
      const pts = [...m[3].matchAll(/\(\s*(-?\d+)\s+(-?\d+)\s*\)/g)].map((p) => [+p[1], +p[2]]);
      for (let i = 0; i + 1 < pts.length; i++) {
        const [x1, y1] = pts[i];
        const [x2, y2] = pts[i + 1];
        const hw = w / 2;
        const rect = x1 === x2
          ? { x1: x1 - hw, y1: Math.min(y1, y2), x2: x1 + hw, y2: Math.max(y1, y2) }
          : { x1: Math.min(x1, x2), y1: y1 - hw, x2: Math.max(x1, x2), y2: y1 + hw };
        shapes.push({ net: cur, layer, ...rect });
      }
    }
  }
}

const overlap = (a, b) => a.x1 < b.x2 && a.x2 > b.x1 && a.y1 < b.y2 && a.y2 > b.y1;

const perNet = {};
for (const net of ['VDD', 'VSS']) {
  const s = shapes.filter((s) => s.net === net);
  perNet[net] = { shapes: s.length, byLayer: s.reduce((a, x) => ((a[x.layer] = (a[x.layer] || 0) + 1), a), {}) };
}

const results = [];
for (const m of macros) {
  const row = { macro: m.name, vccd1: { net: 'VDD', railsTouched: 0, railsTotal: 0 }, vssd1: { net: 'VSS', railsTouched: 0, railsTotal: 0 } };
  for (const pin of ['vccd1', 'vssd1']) {
    for (const [layer, lx1, ly1, lx2, ly2] of PINS[pin].rects) {
      row[pin].railsTotal++;
      const r = { x1: m.x + lx1 * dbu, y1: m.y + ly1 * dbu, x2: m.x + lx2 * dbu, y2: m.y + ly2 * dbu };
      const hit = shapes.some((s) => s.net === PINS[pin].net && s.layer === layer && overlap(s, r));
      if (hit) row[pin].railsTouched++;
    }
  }
  results.push(row);
}

const withPower = results.filter((r) => r.vccd1.railsTouched > 0).length;
const withGround = results.filter((r) => r.vssd1.railsTouched > 0).length;
const both = results.filter((r) => r.vccd1.railsTouched > 0 && r.vssd1.railsTouched > 0).length;
const fullV = results.filter((r) => r.vccd1.railsTouched === r.vccd1.railsTotal).length;
const fullG = results.filter((r) => r.vssd1.railsTouched === r.vssd1.railsTotal).length;

const out = {
  file,
  macros: macros.length,
  specialNetShapes: perNet,
  macrosWithAnyPowerRail: withPower,
  macrosWithAnyGroundRail: withGround,
  macrosWithBothNetsTouched: both,
  macrosWithAllPowerRails: fullV,
  macrosWithAllGroundRails: fullG,
  sample: results.slice(0, 4),
};
console.log(JSON.stringify(out, null, 2));
if (jsonOut) fs.writeFileSync(jsonOut, JSON.stringify(out, null, 2));
