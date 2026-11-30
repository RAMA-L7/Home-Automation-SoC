#!/usr/bin/env node
/*
 * RUN-0034 — PDN layer/geometry probe.
 *
 * Reads the SPECIALNETS section of a DEF and reports, per net and layer, the
 * shape count, orientation mix, coordinate pitch and whether shapes exist inside
 * the macro band (y 100..3572 um). Used to choose a connection layer that does
 * not collide with existing straps on the same layer.
 *
 * Usage: node pdn_layer_probe.js <def> [--json out.json]
 */
'use strict';
const fs = require('fs');

const file = process.argv[2];
const ji = process.argv.indexOf('--json');
const jsonOut = ji > 0 ? process.argv[ji + 1] : null;
if (!file) { console.error('usage: node pdn_layer_probe.js <def> [--json out.json]'); process.exit(2); }

const text = fs.readFileSync(file, 'utf8');
const dbu = +(text.match(/UNITS DISTANCE MICRONS (\d+)/) || [0, 1000])[1];
const BAND = { y1: 100 * dbu, y2: 3572 * dbu };

const ss = text.indexOf('\nSPECIALNETS ');
const se = text.indexOf('\nEND SPECIALNETS', ss);
const spec = ss >= 0 ? text.slice(ss + 1, se) : '';

const segRe = /(met[1-5]|li1)\s+(\d+)\s+(?:\+ SHAPE \w+\s+)?((?:\(\s*-?\d+\s+-?\d+\s*\)\s*)+)/g;
const shapes = [];
let cur = null;
for (const line of spec.split(/\r?\n/)) {
  const nm = line.match(/^\s*-\s+(\S+)\s+\(/);
  if (nm) cur = nm[1];
  let m;
  while ((m = segRe.exec(line))) {
    const layer = m[1];
    const w = +m[2];
    if (w === 0) continue;
    const pts = [...m[3].matchAll(/\(\s*(-?\d+)\s+(-?\d+)\s*\)/g)].map((p) => [+p[1], +p[2]]);
    for (let i = 0; i + 1 < pts.length; i++) {
      const [x1, y1] = pts[i], [x2, y2] = pts[i + 1];
      const hw = w / 2;
      const vertical = x1 === x2;
      shapes.push({
        net: cur, layer, w,
        vertical,
        x1: vertical ? x1 - hw : Math.min(x1, x2),
        x2: vertical ? x1 + hw : Math.max(x1, x2),
        y1: vertical ? Math.min(y1, y2) : y1 - hw,
        y2: vertical ? Math.max(y1, y2) : y1 + hw,
      });
    }
  }
}

const inBand = (s) => s.y2 > BAND.y1 && s.y1 < BAND.y2;
const uniq = (a) => [...new Set(a)].sort((x, y) => x - y);

const out = { file, dbu, macroBand: { y1Um: 100, y2Um: 3572 }, byNetLayer: {} };
for (const net of ['VDD', 'VSS']) {
  for (const layer of ['met1', 'met2', 'met3', 'met4', 'met5']) {
    const s = shapes.filter((x) => x.net === net && x.layer === layer);
    if (!s.length) continue;
    const vert = s.filter((x) => x.vertical);
    const horiz = s.filter((x) => !x.vertical);
    const bandShapes = s.filter(inBand);
    // representative fixed coordinates (x for verticals, y for horizontals)
    const coords = uniq(s.map((x) => (x.vertical ? Math.round((x.x2 + x.x1) / 2) : Math.round((x.y2 + x.y1) / 2))));
    const gaps = [];
    for (let i = 1; i < coords.length; i++) gaps.push(coords[i] - coords[i - 1]);
    const commonGap = gaps.length ? gaps.sort((a, b) => a - b)[Math.floor(gaps.length / 2)] : null;
    out.byNetLayer[`${net}/${layer}`] = {
      shapes: s.length,
      vertical: vert.length,
      horizontal: horiz.length,
      widthUm: uniq(s.map((x) => x.w)).map((w) => +(w / dbu).toFixed(3)),
      shapesInMacroBand: bandShapes.length,
      bandXRangeUm: bandShapes.length ? [ +(Math.min(...bandShapes.map((x) => x.x1)) / dbu).toFixed(1), +(Math.max(...bandShapes.map((x) => x.x2)) / dbu).toFixed(1) ] : null,
      bandYRangeUm: bandShapes.length ? [ +(Math.min(...bandShapes.map((x) => x.y1)) / dbu).toFixed(1), +(Math.max(...bandShapes.map((x) => x.y2)) / dbu).toFixed(1) ] : null,
      medianCoordinateGapUm: commonGap === null ? null : +(commonGap / dbu).toFixed(3),
      sampleCoordsUm: coords.slice(0, 5).map((c) => +(c / dbu).toFixed(3)),
    };
  }
}
console.log(JSON.stringify(out, null, 2));
if (jsonOut) fs.writeFileSync(jsonOut, JSON.stringify(out, null, 2));
