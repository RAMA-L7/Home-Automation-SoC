#!/usr/bin/env node
// Print every gate on the worst RUN-0035 path, keeping only RTL-named nets so
// the cone's function can be attributed without guessing. Arguments:
//   node path_gates.js <paths.json> <gate-netlist.v> [pathIndex]
const fs = require('fs');
const [pathsFile, netlistFile, idxArg] = process.argv.slice(2);
const checks = JSON.parse(fs.readFileSync(pathsFile, 'utf8')).checks;
const c = checks[Number(idxArg || 0)];
const seen = new Set();
const insts = [];
for (const s of c.source_path) {
  if (!s.instance || seen.has(s.instance)) continue;
  seen.add(s.instance);
  insts.push(s.instance);
}
const src = fs.readFileSync(netlistFile, 'utf8').split(/\r?\n/);
const idx = {};
for (let i = 0; i < src.length; i++) {
  const m = /sky130_fd_sc_hd__(\w+)\s+(\S+)\s*\($/.exec(src[i]);
  if (m) idx[m[2]] = { i, cell: m[1] };
}
console.log(`# start=${c.startpoint} end=${c.endpoint} slack=${c.slack} stages=${insts.length}`);
for (const n of insts) {
  const e = idx[n];
  if (!e) { console.log('MISSING', n); continue; }
  const body = [];
  for (let j = e.i + 1; j < src.length && src[j].trim() !== ');'; j++) body.push(src[j].trim());
  const named = body.filter((b) => b.includes('\\'));
  console.log(`${e.cell} ${n} | ${named.join(' ') || '-'}`);
}
