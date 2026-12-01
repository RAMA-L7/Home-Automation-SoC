#!/usr/bin/env node
// RUN-0037 — parse OpenROAD's global-route congestion marker report into a
// spatial and layer picture.
//
// Input : the `-congestion_report_file` from global_route (DRC-marker format:
//         one 4-line block per overflow marker, bbox + capacity/usage/congestion).
// Output: totals, distribution by tile, hotspot ranking, macro-band share and a
//         coarse ASCII map, plus JSON/CSV for the report.
const fs = require('fs');
const path = require('path');

const FILE = process.argv[2];
// Output goes to an explicit directory: writing next to the input would modify
// the preserved RUN-0036 evidence (which happened once and was moved back).
const OUTDIR = process.argv[3] || path.dirname(FILE);
const PREFIX = process.argv[4] || 'congestion';
const txt = fs.readFileSync(FILE, 'utf8');

const blocks = txt.split(/violation type:/).slice(1);
const markers = [];
for (const b of blocks) {
  const type = b.split('\n')[0].trim();
  const cm = /capacity:(\d+)\s+usage:(\d+)\s+congestion:(\d+)/.exec(b);
  const bm = /bbox = \(([-\d.]+), ([-\d.]+)\) - \(([-\d.]+), ([-\d.]+)\)/.exec(b);
  if (!cm || !bm) continue;
  markers.push({
    type,
    capacity: +cm[1],
    usage: +cm[2],
    congestion: +cm[3],
    x0: +bm[1], y0: +bm[2], x1: +bm[3], y1: +bm[4],
  });
}

// Floorplan constants from RUN-0032/RUN-0036 config (microns).
const MACRO = { x0: 100, y0: 100, w: 683.1, h: 416.54, px: 703.1, py: 436.54, cols: 10, rows: 8 };
const BAND_BOTTOM = MACRO.y0;
const BAND_TOP = MACRO.y0 + (MACRO.rows - 1) * MACRO.py + MACRO.h; // 3585.3
const DIE_W = 7300, DIE_H = 5000;

// Spatial bins: 100 um cells.
const BIN = 100;
const bins = new Map();
const layerish = new Map();
let totalCong = 0, hCount = 0, vCount = 0;

function insideMacro(x, y) {
  const cx = Math.floor((x - MACRO.x0) / MACRO.px);
  const cy = Math.floor((y - MACRO.y0) / MACRO.py);
  if (cx < 0 || cy < 0 || cx >= MACRO.cols || cy >= MACRO.rows) return null;
  const mx = MACRO.x0 + cx * MACRO.px;
  const my = MACRO.y0 + cy * MACRO.py;
  if (x >= mx && x <= mx + MACRO.w && y >= my && y <= my + MACRO.h) return { cx, cy };
  return null;
}

for (const m of markers) {
  const cx = (m.x0 + m.x1) / 2;
  const cy = (m.y0 + m.y1) / 2;
  totalCong += m.congestion;
  if (/^Horizontal/i.test(m.type)) hCount += m.congestion; else vCount += m.congestion;
  const key = `${Math.floor(cx / BIN)},${Math.floor(cy / BIN)}`;
  bins.set(key, (bins.get(key) || 0) + m.congestion);
  const inM = insideMacro(cx, cy);
  const k2 = inM ? 'inside_macro' : (cy >= BAND_BOTTOM && cy <= BAND_TOP ? 'macro_band_gap' : (cy < BAND_BOTTOM ? 'below_band' : 'above_band'));
  layerish.set(k2, (layerish.get(k2) || 0) + m.congestion);
}

const ranked = [...bins.entries()].map(([k, v]) => {
  const [bx, by] = k.split(',').map(Number);
  return { x: bx * BIN, y: by * BIN, congestion: v };
}).sort((a, b) => b.congestion - a.congestion);

const cum = (arr, n) => arr.slice(0, n).reduce((s, e) => s + e.congestion, 0);
const markerTotal = markers.length;

// ASCII map, 200 um cells, rows top-down.
const COARSE = 200;
const grid = new Map();
for (const m of markers) {
  const cx = (m.x0 + m.x1) / 2, cy = (m.y0 + m.y1) / 2;
  const k = `${Math.floor(cx / COARSE)},${Math.floor(cy / COARSE)}`;
  grid.set(k, (grid.get(k) || 0) + m.congestion);
}
let ascii = '';
const rows = Math.ceil(DIE_H / COARSE);
const cols = Math.ceil(DIE_W / COARSE);
for (let r = rows - 1; r >= 0; r--) {
  let line = '';
  for (let c = 0; c < cols; c++) {
    const v = grid.get(`${c},${r}`) || 0;
    line += v === 0 ? '.' : v < 5 ? ':' : v < 20 ? '+' : v < 60 ? '*' : '#';
  }
  ascii += line + '\n';
}

const out = {
  markers: markerTotal,
  total_congestion: totalCong,
  by_orientation: { horizontal: hCount, vertical: vCount },
  by_region: Object.fromEntries(layerish),
  band: { bottom_um: BAND_BOTTOM, top_um: BAND_TOP, die: [DIE_W, DIE_H] },
  top_bins_100um: ranked.slice(0, 20),
  concentration: {
    top10_share: +(cum(ranked, 10) / totalCong * 100).toFixed(2),
    top50_share: +(cum(ranked, 50) / totalCong * 100).toFixed(2),
    top200_share: +(cum(ranked, 200) / totalCong * 100).toFixed(2),
    occupied_bins_100um: ranked.length,
    macrobins_possible: (DIE_W / BIN) * (DIE_H / BIN),
  },
};

fs.writeFileSync(path.join(OUTDIR, PREFIX + '_spatial.json'), JSON.stringify(out, null, 2));
fs.writeFileSync(path.join(OUTDIR, PREFIX + '_ascii.txt'), ascii);
fs.writeFileSync(path.join(OUTDIR, PREFIX + '_bins100.csv'),
  'x_um,y_um,congestion\n' + ranked.map(r => `${r.x},${r.y},${r.congestion}`).join('\n') + '\n');

console.log(JSON.stringify({ ...out, top_bins_100um: ranked.slice(0, 8) }, null, 2));
console.log('\nASCII map (200um cells, #=>=60, *=20-59, +=5-19, :=1-4, .=0; top row = die top):');
console.log(ascii);
