#!/usr/bin/env node
// RUN-0035 — classify the extracted worst setup paths into root-cause clusters.
//
// Input : audit/paths_max.json  (OpenROAD report_checks -format json)
// Output: audit/path_classes.json, audit/path_classes.csv, printed summary
//
// Per path this computes, from the pin-by-pin arrival times in the JSON:
//   * cell delay   = arrival(out pin) - arrival(in pin) within one instance
//   * net delay    = arrival(next cell in pin) - arrival(driver out pin)
//   * stage count  = distinct instances on the data path
//   * buffer count = instances whose cell is buf_* / clkbuf_* / wireNNN*
//   * Manhattan start->end distance and sum of per-net Manhattan spans
//   * launch/capture clock insertion and skew from the clock paths
//   * startpoint / endpoint classes (macro pin kind or flop)
// and groups the paths by (start class, end class, root-cause shape).
//
// Coordinates in the JSON are metres; everything here is reported in microns.

const fs = require('fs');
const path = require('path');

const ROOT = path.resolve(__dirname, '..');
const IN = path.join(ROOT, 'audit', process.argv[2] || 'paths_max.json');
const SUF = process.argv[3] || '';
const doc = JSON.parse(fs.readFileSync(IN, 'utf8'));
const checks = doc.checks.filter(c => c.type === 'check');

const U = 1e6; // metres -> microns
const macroPinKinds = ['addr0', 'addr1', 'din0', 'wmask0', 'csb0', 'csb1', 'web0', 'clk0', 'clk1', 'dout0', 'dout1'];

function macroKind(pin, instance) {
  if (!instance || !instance.includes('u_macro')) return null;
  const local = pin.slice(instance.length + 1);
  for (const k of macroPinKinds) if (local.startsWith(k)) return k;
  return 'macro_other';
}

function isFlop(cell) {
  return /__(df|sdf|edf)/.test(cell || '');
}

function isBuffer(cell) {
  return /(^|__)(buf_|clkbuf_)/.test(cell || '');
}

function startClass(c) {
  if (macroKind(c.startpoint, c.startpoint.split('/')[0])) return 'macro_' + macroKind(c.startpoint, c.startpoint.split('/')[0]);
  const first = c.source_path[0];
  if (first && isFlop(first.cell)) return 'flop';
  return 'other';
}

function endClass(c) {
  const inst = c.endpoint.includes('u_macro') ? c.endpoint.split('/')[0] : null;
  const mk = inst && macroKind(c.endpoint, inst);
  if (mk) return 'macro_' + mk;
  const last = c.source_path[c.source_path.length - 1];
  if (last && isFlop(last.cell)) return 'flop';
  return 'other';
}

function manhattan(a, b) {
  if (!a || !b || a.x == null || b.x == null) return 0;
  return (Math.abs(a.x - b.x) + Math.abs(a.y - b.y)) * U;
}

function analyze(c) {
  const p = c.source_path;
  let cellDelay = 0, netDelay = 0, bufferDelay = 0, clockBufDelay = 0;
  let bufferCount = 0;
  let maxSlew = 0, maxCap = 0, maxCellDelay = 0, maxCellName = '';
  const instances = new Set();
  let netSpan = 0;
  const cellDelays = [];

  for (let i = 0; i < p.length; i++) {
    const e = p[i];
    if (e.instance) instances.add(e.instance);
    if (e.slew) maxSlew = Math.max(maxSlew, e.slew);
    if (e.capacitance) maxCap = Math.max(maxCap, e.capacitance);
    if (isBuffer(e.cell)) { bufferCount++; }
    const prev = p[i - 1];
    if (!prev) continue;
    if (prev.instance === e.instance && prev.pin !== e.pin) {
      const d = e.arrival - prev.arrival;
      cellDelay += d;
      cellDelays.push({ cell: e.cell, pin: e.pin, delay: d });
      if (isBuffer(e.cell)) bufferDelay += d;
      if (d > maxCellDelay) { maxCellDelay = d; maxCellName = e.cell; }
    } else if (prev.net && e.net === prev.net && prev.instance !== e.instance) {
      netDelay += e.arrival - prev.arrival;
      netSpan += manhattan(prev, e);
    }
  }

  const launch = c.source_clock_path.length ? c.source_clock_path[c.source_clock_path.length - 1].arrival : 0;
  const capture = c.target_clock_path.length ? c.target_clock_path[c.target_clock_path.length - 1].arrival : 0;
  cellDelays.sort((a, b) => b.delay - a.delay);

  const nets = p.map(e => e.net).filter(Boolean);
  const named = nets.filter(n => /[a-z]\./i.test(n));

  return {
    slack: c.slack, dataArrival: c.data_arrival_time, required: c.required_time,
    start: c.startpoint, end: c.endpoint,
    startClass: startClass(c), endClass: endClass(c),
    stages: instances.size, buffers: bufferCount,
    cellDelay, netDelay, bufferDelay,
    cellPct: cellDelay / (cellDelay + netDelay || 1),
    netPct: netDelay / (cellDelay + netDelay || 1),
    maxCellDelay, maxCellName,
    maxSlew, maxCap,
    startEndDist: manhattan(p[0], p[p.length - 1]),
    netSpan,
    launchInsertion: launch, captureInsertion: capture, skew: capture - launch,
    topCells: cellDelays.slice(0, 3),
    namedNets: [...new Set(named)].slice(0, 6),
  };
}

const rows = checks.map(analyze).sort((a, b) => a.slack - b.slack);

function stats(v) {
  const s = [...v].sort((a, b) => a - b);
  const sum = s.reduce((x, y) => x + y, 0);
  const q = f => s[Math.min(s.length - 1, Math.floor(f * (s.length - 1)))];
  return { n: s.length, min: s[0], p50: q(0.5), p95: q(0.95), max: s[s.length - 1], mean: sum / s.length };
}

function round(o) {
  if (Array.isArray(o)) return o.map(round);
  if (o && typeof o === 'object') { const r = {}; for (const k in o) r[k] = round(o[k]); return r; }
  if (typeof o === 'number') return +o.toPrecision(6);
  return o;
}

// Clusters: the question is *why* a path is slow, so the key combines the
// start/end classes with the dominant delay mechanism.
function mechanism(r) {
  if (r.bufferDelay / (r.cellDelay || 1) > 0.5) return 'buffer_chain_dominated';
  if (r.netPct > 0.5) return 'wire_dominated';
  if (r.stages >= 60) return 'logic_depth_dominated';
  return 'cell_logic_mixed';
}

for (const r of rows) r.mechanism = mechanism(r);

const groups = new Map();
for (const r of rows) {
  const key = `${r.startClass} -> ${r.endClass}`;
  if (!groups.has(key)) groups.set(key, []);
  groups.get(key).push(r);
}
const summary = [...groups.entries()].map(([key, rs]) => ({
  key, count: rs.length,
  worstSlack: Math.min(...rs.map(r => r.slack)),
  medianSlack: stats(rs.map(r => r.slack)).p50,
  medianStages: stats(rs.map(r => r.stages)).p50,
  medianBuffers: stats(rs.map(r => r.buffers)).p50,
  medianCellPct: stats(rs.map(r => r.cellPct)).p50,
  medianDist: stats(rs.map(r => r.startEndDist)).p50,
  mechanisms: rs.reduce((m, r) => (m[r.mechanism] = (m[r.mechanism] || 0) + 1, m), {}),
})).sort((a, b) => a.worstSlack - b.worstSlack);

const out = {
  source: 'audit/paths_max.json',
  generated: new Date().toISOString(),
  paths: rows.length,
  note: 'slack/arrival in seconds; distances in um; delays in seconds',
  overall: {
    slack: stats(rows.map(r => r.slack)),
    stages: stats(rows.map(r => r.stages)),
    buffers: stats(rows.map(r => r.buffers)),
    cellDelay: stats(rows.map(r => r.cellDelay)),
    netDelay: stats(rows.map(r => r.netDelay)),
    startEndDist: stats(rows.map(r => r.startEndDist)),
    launchInsertion: stats(rows.map(r => r.launchInsertion)),
    skew: stats(rows.map(r => r.skew)),
    maxSlew: stats(rows.map(r => r.maxSlew)),
  },
  groups: summary,
  top20: rows.slice(0, 20),
};
fs.writeFileSync(path.join(ROOT, 'audit', 'path_classes'+SUF+'.json'), JSON.stringify(round(out), null, 2));

const cols = ['slack', 'dataArrival', 'startClass', 'endClass', 'mechanism', 'stages', 'buffers', 'cellDelay', 'netDelay', 'startEndDist', 'maxSlew', 'start', 'end'];
const csv = [cols.join(',')].concat(rows.map(r => cols.map(c => {
  const v = r[c];
  return typeof v === 'number' ? v.toExponential(4) : String(v).replace(/,/g, ';');
}).join(','))).join('\n');
fs.writeFileSync(path.join(ROOT, 'audit', 'path_classes'+SUF+'.csv'), csv + '\n');

const fmt = t => `${(t * 1e9).toFixed(2)} ns`;
console.log(`paths: ${rows.length}`);
console.log(`slack      min ${fmt(out.overall.slack.min)}  p50 ${fmt(out.overall.slack.p50)}  max ${fmt(out.overall.slack.max)}`);

console.log(`stages     p50 ${out.overall.stages.p50}  max ${out.overall.stages.max}`);
console.log(`buffers    p50 ${out.overall.buffers.p50}  max ${out.overall.buffers.max}`);
console.log(`cellDelay  p50 ${fmt(out.overall.cellDelay.p50)}  p95 ${fmt(out.overall.cellDelay.p95)}  max ${fmt(out.overall.cellDelay.max)}`);
console.log(`netDelay   p50 ${fmt(out.overall.netDelay.p50)}  p95 ${fmt(out.overall.netDelay.p95)}  max ${fmt(out.overall.netDelay.max)}`);
console.log(`start->end p50 ${out.overall.startEndDist.p50.toFixed(0)} um  max ${out.overall.startEndDist.max.toFixed(0)} um`);
console.log(`insertion  p50 ${fmt(out.overall.launchInsertion.p50)}  range ${fmt(out.overall.launchInsertion.min)}..${fmt(out.overall.launchInsertion.max)}`);
console.log(`skew       p50 ${fmt(out.overall.skew.p50)}  range ${fmt(out.overall.skew.min)}..${fmt(out.overall.skew.max)}`);
console.log('\nclusters by start -> end:');
for (const g of summary) {
  console.log(`  ${g.key.padEnd(18)} n=${String(g.count).padStart(3)} worst=${fmt(g.worstSlack).padStart(9)} stages=${String(g.medianStages).padStart(3)} bufs=${String(g.medianBuffers).padStart(3)} cell%=${(g.medianCellPct * 100).toFixed(0).padStart(3)} dist=${String(Math.round(g.medianDist)).padStart(4)}um  ${JSON.stringify(g.mechanisms)}`);
}
console.log('\nworst 5 paths:');
for (const r of rows.slice(0, 5)) {
  console.log(`  ${fmt(r.slack).padStart(9)}  ${r.startClass} -> ${r.endClass}  stages=${r.stages} bufs=${r.buffers} cell=${fmt(r.cellDelay)} net=${fmt(r.netDelay)} dist=${Math.round(r.startEndDist)}um`);
  console.log(`      ${r.start} -> ${r.end}`);
  console.log(`      top cells: ${r.topCells.map(t => `${t.cell}:${(t.delay * 1e9).toFixed(2)}ns`).join(', ')}`);
  if (r.namedNets.length) console.log(`      named nets: ${r.namedNets.join(', ')}`);
}
