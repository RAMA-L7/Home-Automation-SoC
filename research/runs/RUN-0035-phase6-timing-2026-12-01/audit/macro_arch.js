#!/usr/bin/env node
// RUN-0035 — Workstream 2: quantify the macro address/control distribution that
// the architectural options (hierarchical address distribution, bank-local
// decode, source-side replication, registered distribution, address fanout
// segmentation) would act on.
//
// Input: RUN-0033 audit/macro_locality.csv (read-only) — one row per macro
// input pin with its driver, driver master, dx/dy and Manhattan distance, built
// from the same legal CTS database this run measures. Re-deriving it would just
// repeat that measurement, so it is reused rather than recomputed.
//
// Output: audit/macro_arch.json + printed table.

const fs = require('fs');
const path = require('path');
const ROOT = path.resolve(__dirname, '..');

const CSV = path.resolve(ROOT, '..', 'RUN-0033-physical-bottleneck-2026-11-30', 'audit', 'macro_locality.csv');
const lines = fs.readFileSync(CSV, 'utf8').trim().split('\n');
const head = lines[0].split(',');
const rows = lines.slice(1).map(l => {
  const p = l.split(',');
  const o = {};
  head.forEach((h, i) => (o[h] = p[i]));
  o.dist_um = +o.dist_um;
  return o;
});

function pinClass(pin) {
  const base = pin.replace(/\[\d+\]/g, '');
  return base;
}
const byClass = {};
for (const r of rows) {
  const c = pinClass(r.pin);
  byClass[c] ||= { pins: 0, nets: new Set(), drivers: new Set(), masters: {}, dist: [] };
  byClass[c].pins++;
  byClass[c].nets.add(r.net);
  byClass[c].drivers.add(r.driver);
  byClass[c].masters[r.driver_master] = (byClass[c].masters[r.driver_master] || 0) + 1;
  byClass[c].dist.push(r.dist_um);
}

const q = (a, f) => { const s = [...a].sort((x, y) => x - y); return s[Math.floor(f * (s.length - 1))]; };
const out = {};
for (const [c, v] of Object.entries(byClass)) {
  // Fanout of each distinct driver net = number of macro pins it reaches.
  const fan = {};
  for (const r of rows) if (pinClass(r.pin) === c) fan[r.net] = (fan[r.net] || 0) + 1;
  const f = Object.values(fan);
  out[c] = {
    pins: v.pins,
    distinctNets: v.nets.size,
    distinctDrivers: v.drivers.size,
    fanoutPerNet: { min: Math.min(...f), median: q(f, 0.5), max: Math.max(...f) },
    distUm: { median: +q(v.dist, 0.5).toFixed(1), p90: +q(v.dist, 0.9).toFixed(1), max: +Math.max(...v.dist).toFixed(1) },
    driverMasters: Object.entries(v.masters).sort((a, b) => b[1] - a[1]).slice(0, 6),
  };
}

const totalPins = rows.length;
const totalNets = new Set(rows.map(r => r.net)).size;
const addrPins = rows.filter(r => /^addr/.test(r.pin)).length;
const addrNets = new Set(rows.filter(r => /^addr/.test(r.pin)).map(r => r.net)).size;

const doc = {
  source: 'RUN-0033/audit/macro_locality.csv (legal CTS DB, placement-parasitic STA)',
  generated: new Date().toISOString(),
  macroInputPins: totalPins,
  macroInputNets: totalNets,
  addressPins: addrPins,
  addressNets: addrNets,
  note: 'addr0+addr1 are 720 pins each; one net per bit fans out to every macro instance, so an address bit is a 80-load broadcast net.',
  classes: out,
};
fs.writeFileSync(path.join(ROOT, 'audit', 'macro_arch.json'), JSON.stringify(doc, null, 2));

console.log(`macro input pins ${totalPins} over ${totalNets} nets; address pins ${addrPins} over ${addrNets} nets`);
console.log('class      pins  nets drivers  fanout(min/med/max)   dist med/p90/max um   top driver');
for (const [c, v] of Object.entries(out).sort((a, b) => b[1].pins - a[1].pins)) {
  console.log(`${c.padEnd(10)} ${String(v.pins).padStart(4)}  ${String(v.distinctNets).padStart(4)} ${String(v.distinctDrivers).padStart(6)}   ${String(v.fanoutPerNet.min).padStart(3)}/${String(v.fanoutPerNet.median).padStart(3)}/${String(v.fanoutPerNet.max).padStart(3)}         ${String(v.distUm.median).padStart(6)}/${String(v.distUm.p90).padStart(6)}/${String(v.distUm.max).padStart(6)}   ${v.driverMasters[0][0].replace('sky130_fd_sc_hd__', '')} x${v.driverMasters[0][1]}`);
}
