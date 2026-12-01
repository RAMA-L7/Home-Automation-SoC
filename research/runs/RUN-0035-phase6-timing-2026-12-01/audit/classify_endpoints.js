#!/usr/bin/env node
// RUN-0035 — attribute setup TNS to endpoint classes and to startpoint cones.
//
// Inputs:
//   audit/paths_all_end.txt    report_checks -format end, every violating endpoint
//   audit/paths_all_short.txt  report_checks -format short, same paths (startpoint)
// Both reports are emitted in the same order, so they are paired by index; the
// endpoint instance name from the short form is checked against the end form
// (which carries the /D pin) and the script fails if the pairing breaks.
//
// Output: audit/endpoint_classes.json, audit/startpoint_tns.json + printed table

const fs = require('fs');
const path = require('path');
const ROOT = path.resolve(__dirname, '..');
const read = f => fs.readFileSync(path.join(ROOT, 'audit', f), 'utf8');

const lines = read('paths_all_end.txt').split('\n');
const rows = [];
const re = /^(\S+)\s+\(([^)]+)\)\s+([-\d.]+)\s+([-\d.]+)\s+([-\d.]+)\s+\(VIOLATED\)/;
for (const l of lines) {
  const m = re.exec(l.trim());
  if (m) rows.push({ endpoint: m[1], cell: m[2], required: +m[3], actual: +m[4], slack: +m[5] });
}

const short = read('paths_all_short.txt').split('Startpoint: ').slice(1).map(b => {
  const l = b.split('\n');
  return { start: l[0].split(' ')[0], endInst: l[1].replace('Endpoint: ', '').split(' ')[0] };
});

if (short.length !== rows.length) {
  throw new Error(`report length mismatch: short ${short.length} vs end ${rows.length}`);
}
for (let i = 0; i < rows.length; i++) {
  const inst = rows[i].endpoint.split('/')[0];
  if (inst !== short[i].endInst) throw new Error(`pairing mismatch at ${i}: ${inst} vs ${short[i].endInst}`);
}

const macroKinds = ['addr0', 'addr1', 'din0', 'wmask0', 'csb0', 'csb1', 'web0', 'clk0', 'clk1', 'dout0', 'dout1'];
function kind(r) {
  if (r.endpoint.includes('u_macro')) {
    const local = r.endpoint.slice(r.endpoint.indexOf('u_macro') + 'u_macro/'.length);
    for (const k of macroKinds) if (local.startsWith(k)) return 'macro_' + k;
    return 'macro_other';
  }
  if (/__(df|sdf|edf)/.test(r.cell)) return 'flop_D';
  return 'other';
}

const tnsAll = rows.reduce((s, r) => s + r.slack, 0);
for (let i = 0; i < rows.length; i++) {
  rows[i].kind = kind(rows[i]);
  rows[i].startpoint = short[i].start;
}

const byKind = {};
for (const r of rows) {
  byKind[r.kind] ||= { count: 0, tns: 0, worst: 0, cells: {} };
  byKind[r.kind].count++;
  byKind[r.kind].tns += r.slack;
  byKind[r.kind].worst = Math.min(byKind[r.kind].worst, r.slack);
  byKind[r.kind].cells[r.cell] = (byKind[r.kind].cells[r.cell] || 0) + 1;
}

const byStart = {};
for (const r of rows) {
  byStart[r.startpoint] ||= { endpoints: 0, tns: 0 };
  byStart[r.startpoint].endpoints++;
  byStart[r.startpoint].tns += r.slack;
}
const startpoints = Object.entries(byStart)
  .map(([s, v]) => ({ startpoint: s, endpoints: v.endpoints, tns_ns: +v.tns.toFixed(3) }))
  .sort((a, b) => a.tns_ns - b.tns_ns);
fs.writeFileSync(path.join(ROOT, 'audit', 'startpoint_tns.json'), JSON.stringify(startpoints, null, 2));

const top = startpoints[0];
const out = {
  source: 'audit/paths_all_end.txt + audit/paths_all_short.txt (paired by index, verified)',
  generated: new Date().toISOString(),
  violatingEndpoints: rows.length,
  tns_ns: +tnsAll.toFixed(3),
  wns_ns: Math.min(...rows.map(r => r.slack)),
  distinctStartpoints: startpoints.length,
  topCone: {
    startpoint: top.startpoint,
    endpoints: top.endpoints,
    tns_ns: top.tns_ns,
    share: top.tns_ns / tnsAll,
  },
  classes: Object.entries(byKind).map(([k, v]) => ({
    class: k, endpoints: v.count, tns_ns: +v.tns.toFixed(3),
    tnsShare: +(v.tns / tnsAll).toFixed(4), worst_ns: +v.worst.toFixed(3),
    topCells: Object.entries(v.cells).sort((a, b) => b[1] - a[1]).slice(0, 4),
  })).sort((a, b) => a.tns_ns - b.tns_ns),
};
fs.writeFileSync(path.join(ROOT, 'audit', 'endpoint_classes.json'), JSON.stringify(out, null, 2));

console.log(`violating endpoints ${rows.length}  TNS ${tnsAll.toFixed(1)} ns  WNS ${out.wns_ns.toFixed(2)} ns`);
console.log(`distinct startpoints ${startpoints.length}`);
console.log(`top cone ${top.startpoint}: ${top.endpoints} endpoints, TNS ${top.tns_ns.toFixed(1)} ns (${(out.topCone.share * 100).toFixed(1)}% of TNS)`);
console.log('\nby endpoint class (sorted by TNS):');
for (const c of out.classes) {
  console.log(`  ${c.class.padEnd(12)} n=${String(c.endpoints).padStart(4)}  TNS=${c.tns_ns.toFixed(1).padStart(9)} ns  ${(c.tnsShare * 100).toFixed(1).padStart(5)}%  worst=${c.worst_ns.toFixed(2)}  ${c.topCells.map(t => t[0].replace('sky130_fd_sc_hd__', '') + ':' + t[1]).slice(0, 3).join(' ')}`);
}
