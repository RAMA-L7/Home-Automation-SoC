#!/usr/bin/env node
/*
 * RUN-0033 Track B — placement-coordinate statistics straight from DEF.
 *
 * Hypothesis under test: resizer/CTS buffers are inserted at (or near) their
 * driver's coordinate, so the post-repair database contains large stacks of
 * instances at identical or near-identical sites. A detailed placer then has to
 * untangle thousands of overlapping instances, which is a plausible cause of the
 * observed 10-13 minute no-output stall.
 *
 * Usage: node def_placement_stats.js <file.def> [--json out.json]
 */
'use strict';
const fs = require('fs');

const file = process.argv[2];
const ji = process.argv.indexOf('--json');
const jsonOut = ji > 0 ? process.argv[ji + 1] : null;
if (!file) { console.error('usage: node def_placement_stats.js <file.def> [--json out.json]'); process.exit(2); }

const text = fs.readFileSync(file, 'utf8');
const start = text.indexOf('\nCOMPONENTS ');
if (start < 0) { console.error('no COMPONENTS section'); process.exit(1); }
const end = text.indexOf('\nEND COMPONENTS', start);
const section = text.slice(start + 1, end);

const re = /^\s*-\s+(\S+)\s+(\S+)\s+\+\s+(?:SOURCE\s+\S+\s+\+\s+)?(PLACED|FIXED)\s+\(\s*(-?\d+)\s+(-?\d+)\s*\)\s+(\S+)/;
const coord = new Map();
const byMaster = new Map();
let placed = 0, unplaced = 0, fixed = 0;
const masters = new Map();

for (const line of section.split(/\r?\n/)) {
  if (!line.startsWith('    - ')) continue;
  const m = line.match(re);
  if (!m) { unplaced++; continue; }
  const [, name, master, status, x, y, orient] = m;
  placed++;
  if (status === 'FIXED') fixed++;
  masters.set(master, (masters.get(master) || 0) + 1);
  const key = x + ' ' + y;
  coord.set(key, (coord.get(key) || 0) + 1);
  if (!byMaster.has(master)) byMaster.set(master, new Map());
  const mm = byMaster.get(master);
  mm.set(key, (mm.get(key) || 0) + 1);
}

const counts = [...coord.values()].sort((a, b) => b - a);
const stacked = counts.filter((c) => c > 1);
const stackedInsts = stacked.reduce((a, b) => a + b, 0);

// distance histogram between stacked instances is not recoverable from DEF
// alone, but identical-coordinate stacks are the worst case for a legalizer.
const topMasters = [...byMaster.entries()]
  .map(([master, m]) => {
    const cs = [...m.values()].sort((a, b) => b - a);
    return {
      master,
      instances: cs.reduce((a, b) => a + b, 0),
      uniqueSites: cs.length,
      maxStack: cs[0],
      stackedInsts: cs.filter((c) => c > 1).reduce((a, b) => a + b, 0),
    };
  })
  .sort((a, b) => b.stackedInsts - a.stackedInsts)
  .slice(0, 12);

const out = {
  file,
  placed,
  unplaced,
  fixed,
  uniqueSites: coord.size,
  sitesWithMultipleInstances: stacked.length,
  instancesOnSharedSites: stackedInsts,
  maxStack: counts[0] || 0,
  topMasters,
};
console.log(JSON.stringify(out, null, 2));
if (jsonOut) fs.writeFileSync(jsonOut, JSON.stringify(out, null, 2));
