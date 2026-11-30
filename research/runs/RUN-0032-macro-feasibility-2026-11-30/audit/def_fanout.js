#!/usr/bin/env node
/*
 * RUN-0032 — fanout histogram straight from a DEF NETS section.
 *
 * Used to measure what buffer insertion actually did: same design, same
 * placement, before (placed.def) and after (repaired.def / cts.def).
 *
 * Fanout counts every connection entry, so it matches the RUN-0031 definition
 * (pin count on the net), not "number of sinks".
 *
 * Usage: node def_fanout.js <file.def> [--json out.json]
 */
'use strict';
const fs = require('fs');

const file = process.argv[2];
const jsonIdx = process.argv.indexOf('--json');
const jsonOut = jsonIdx > 0 ? process.argv[jsonIdx + 1] : null;
if (!file) { console.error('usage: node def_fanout.js <file.def> [--json out.json]'); process.exit(2); }

const text = fs.readFileSync(file, 'utf8');
const start = text.indexOf('\nNETS ');
if (start < 0) { console.error('no NETS section'); process.exit(1); }
const rest = text.slice(start + 1);
const endIdx = rest.search(/\nEND NETS/);
const section = endIdx > 0 ? rest.slice(0, endIdx) : rest;

const nets = [];
let cur = null;
for (const raw of section.split(/\r?\n/)) {
  const line = raw.trim();
  if (line.startsWith('- ')) {
    if (cur) nets.push(cur);
    cur = { name: line.slice(2).trim().split(/\s+/)[0], conns: 0 };
    cur.conns += (line.match(/\(\s*\S+\s+\S+\s*\)/g) || []).length;
  } else if (cur) {
    cur.conns += (line.match(/\(\s*\S+\s+\S+\s*\)/g) || []).length;
    if (line.endsWith(';')) { nets.push(cur); cur = null; }
  }
}
if (cur) nets.push(cur);

const buckets = { '2': 0, '3-7': 0, '8-15': 0, '16-31': 0, '32-63': 0, '64+': 0 };
let totalConns = 0, max = 0, maxNet = '';
const ge64 = [];
for (const n of nets) {
  totalConns += n.conns;
  if (n.conns <= 1) continue;
  if (n.conns === 2) buckets['2']++;
  else if (n.conns <= 7) buckets['3-7']++;
  else if (n.conns <= 15) buckets['8-15']++;
  else if (n.conns <= 31) buckets['16-31']++;
  else if (n.conns <= 63) buckets['32-63']++;
  else { buckets['64+']++; ge64.push(n); }
  if (n.conns > max) { max = n.conns; maxNet = n.name; }
}

const out = {
  file,
  bytes: fs.statSync(file).size,
  nets: nets.length,
  total_connections: totalConns,
  fanout_histogram: buckets,
  nets_at_least_64: ge64.length,
  max_fanout: max,
  max_fanout_net: maxNet,
  worst_10: ge64.sort((a, b) => b.conns - a.conns).slice(0, 10)
    .map(n => ({ net: n.name, pins: n.conns })),
};
console.log(`file: ${file}`);
console.log(`nets: ${out.nets}  connections: ${totalConns}  max fanout: ${max} (${maxNet})`);
console.log(`histogram: ${JSON.stringify(buckets)}  nets>=64: ${ge64.length}`);
if (jsonOut) fs.writeFileSync(jsonOut, JSON.stringify(out, null, 2) + '\n');
