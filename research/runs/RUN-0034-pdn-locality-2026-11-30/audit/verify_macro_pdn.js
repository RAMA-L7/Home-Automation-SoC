#!/usr/bin/env node
/*
 * RUN-0034 — independent verification of macro PDN connectivity.
 *
 * Re-parses the produced DEF and checks, per macro, that
 *   - vccd1's met4 left rail contains at least one VDD M4M5 via,
 *   - every such via lies inside a VDD met5 stripe (so it reaches the grid),
 *   - the same for vssd1 with VSS,
 *   - no via lies inside an opposite-net met5 stripe or the opposite pin's rail,
 *   - no VDD and VSS via share a point.
 * Also reports whether any DRCFILL remains.
 *
 * Usage: node verify_macro_pdn.js <def> [--json out.json]
 */
'use strict';
const fs = require('fs');

const file = process.argv[2];
const ji = process.argv.indexOf('--json');
const jsonOut = ji > 0 ? process.argv[ji + 1] : null;
if (!file) { console.error('usage: node verify_macro_pdn.js <def>'); process.exit(2); }

const text = fs.readFileSync(file, 'utf8');
const DBU = 1000;

// ---- macros ---------------------------------------------------------------
const cs = text.indexOf('\nCOMPONENTS ');
const ce = text.indexOf('\nEND COMPONENTS', cs);
const compRe = /^\s*-\s+(\S+)\s+(\S+)\s+\+\s+(?:SOURCE\s+\S+\s+\+\s+)?(PLACED|FIXED)\s+\(\s*(-?\d+)\s+(-?\d+)\s*\)\s+(\S+)/;
const macros = [];
for (const line of text.slice(cs + 1, ce).split(/\r?\n/)) {
  const m = line.match(compRe);
  if (m && m[2].includes('sky130_sram_2kbyte')) macros.push({ name: m[1], x: +m[4], y: +m[5] });
}

// ---- special nets ---------------------------------------------------------
const ss = text.indexOf('\nSPECIALNETS ');
const se = text.indexOf('\nEND SPECIALNETS', ss);
const spec = text.slice(ss + 1, se);

const vias = [];
const stripes = [];
let cur = null;
for (const line of spec.split(/\r?\n/)) {
  const nm = line.match(/^\s*-\s+(VDD|VSS)\s+\(/);
  if (nm) cur = nm[1];
  if (!cur) continue;
  const vm = line.match(/(?:NEW|\+\s+ROUTED)\s+(met\d)\s+0\s+\+\s+SHAPE\s+STRIPE\s+\(\s*(-?\d+)\s+(-?\d+)\s*\)\s+(\S+)/);
  if (vm) { vias.push({ net: cur, layer: vm[1], x: +vm[2], y: +vm[3], via: vm[4] }); continue; }
  const sm = line.match(/(?:NEW|\+\s+ROUTED)\s+(met\d)\s+(\d+)\s+\+\s+SHAPE\s+STRIPE\s+\(\s*(-?\d+)\s+(-?\d+)\s*\)\s+\(\s*(-?\d+)\s+(-?\d+)\s*\)/);
  if (!sm) continue;
  const [, layer, w, x1, y1, x2, y2] = sm;
  const hw = +w / 2;
  const vertical = x1 === x2;
  stripes.push({
    net: cur, layer,
    x1: vertical ? +x1 - hw : Math.min(+x1, +x2),
    x2: vertical ? +x1 + hw : Math.max(+x1, +x2),
    y1: vertical ? Math.min(+y1, +y2) : +y1 - hw,
    y2: vertical ? Math.max(+y1, +y2) : +y1 + hw,
  });
}

const inRect = (x, y, r) => x >= r.x1 && x <= r.x2 && y >= r.y1 && y <= r.y2;

// LEF rails (local um)
const RAIL = {
  VDD: { pin: 'vccd1', x1: 4.76, y1: 4.76, x2: 6.5, y2: 411.78 },
  VSS: { pin: 'vssd1', x1: 1.36, y1: 1.36, x2: 3.1, y2: 415.18 },
};

const met5 = { VDD: stripes.filter((s) => s.net === 'VDD' && s.layer === 'met5'), VSS: stripes.filter((s) => s.net === 'VSS' && s.layer === 'met5') };
const met5Opp = { VDD: met5.VSS, VSS: met5.VDD };

const results = macros.map((mac) => {
  const row = { macro: mac.name };
  for (const net of ['VDD', 'VSS']) {
    const r = RAIL[net];
    const rect = { x1: mac.x + r.x1 * DBU, y1: mac.y + r.y1 * DBU, x2: mac.x + r.x2 * DBU, y2: mac.y + r.y2 * DBU };
    const myVias = vias.filter((v) => v.net === net && v.layer === 'met4' && v.via === 'M4M5_PR' && inRect(v.x, v.y, rect));
    const onSame = myVias.filter((v) => met5[net].some((s) => inRect(v.x, v.y, s)));
    const onOpp = myVias.filter((v) => met5Opp[net].some((s) => inRect(v.x, v.y, s)));
    row[net] = {
      railVias: myVias.length,
      viasOnSameNetMet5: onSame.length,
      viasOnOppositeNetMet5: onOpp.length,
      connected: myVias.length > 0 && myVias.length === onSame.length && onOpp.length === 0,
    };
  }
  return row;
});

// ---- shorts ---------------------------------------------------------------
const key = (v) => `${v.x},${v.y}`;
const vddPts = new Set(vias.filter((v) => v.net === 'VDD').map(key));
const sharedVias = vias.filter((v) => v.net === 'VSS' && vddPts.has(key(v))).length;
const vddViaInVssRail = vias.filter((v) => v.net === 'VDD' && v.layer === 'met4').filter((v) => {
  return macros.some((m) => inRect(v.x, v.y, { x1: m.x + RAIL.VSS.x1 * DBU, y1: m.y + RAIL.VSS.y1 * DBU, x2: m.x + RAIL.VSS.x2 * DBU, y2: m.y + RAIL.VSS.y2 * DBU }));
}).length;
const vssViaInVddRail = vias.filter((v) => v.net === 'VSS' && v.layer === 'met4').filter((v) => {
  return macros.some((m) => inRect(v.x, v.y, { x1: m.x + RAIL.VDD.x1 * DBU, y1: m.y + RAIL.VDD.y1 * DBU, x2: m.x + RAIL.VDD.x2 * DBU, y2: m.y + RAIL.VDD.y2 * DBU }));
}).length;

const connectedVdd = results.filter((r) => r.VDD.connected).length;
const connectedVss = results.filter((r) => r.VSS.connected).length;
const terminals = connectedVdd + connectedVss;

const out = {
  file,
  macros: macros.length,
  terminalsConnected: `${terminals}/160`,
  macrosWithPower: `${connectedVdd}/80`,
  macrosWithGround: `${connectedVss}/80`,
  vias: vias.filter((v) => v.layer === 'met4' && v.via === 'M4M5_PR').length,
  minViasPerMacroPerNet: Math.min(...results.map((r) => Math.min(r.VDD.railVias, r.VSS.railVias))),
  shorts: { sharedVddVssViaPoints: sharedVias, vddViaInVssRail, vssViaInVddRail, viasOnOppositeNetMet5: results.reduce((a, r) => a + r.VDD.viasOnOppositeNetMet5 + r.VSS.viasOnOppositeNetMet5, 0) },
  drcfillRemaining: (spec.match(/\+ SHAPE DRCFILL/g) || []).length,
  sample: results.slice(0, 3),
};
const ok = connectedVdd === 80 && connectedVss === 80 &&
  out.shorts.sharedVddVssViaPoints === 0 && vddViaInVssRail === 0 && vssViaInVddRail === 0 && out.shorts.viasOnOppositeNetMet5 === 0;
out.VERDICT = ok ? 'PASS' : 'FAIL';
console.log(JSON.stringify(out, null, 2));
if (jsonOut) fs.writeFileSync(jsonOut, JSON.stringify(out, null, 2));
process.exit(ok ? 0 : 1);
