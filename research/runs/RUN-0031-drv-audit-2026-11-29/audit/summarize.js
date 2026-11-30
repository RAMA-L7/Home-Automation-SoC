#!/usr/bin/env node
/*
 * RUN-0031 — turn audit.json into the tables used by the report.
 *
 * Two groupings:
 *   1. by violation kind and limit (what the tool enforced),
 *   2. by "family": macro address/control buses vs. standard-cell fanout nets,
 *      decided from the load-cell mix and the net name, not hand-picked counts.
 *
 * Usage: node summarize.js <audit.json> [--json <out.json>]
 */
'use strict';
const fs = require('fs');

const file = process.argv[2];
if (!file) { console.error('usage: node summarize.js <audit.json> [--json out]'); process.exit(2); }
const audit = JSON.parse(fs.readFileSync(file, 'utf8'));
const nets = audit.nets;

const isMacroLoad = (n) => {
  const m = n.loadCellMix || {};
  return Object.keys(m).some(c => c.startsWith('sky130_sram_'));
};

function family(n) {
  if (/^core\.pc\[\d+\]$/.test(n.net) && isMacroLoad(n)) return 'A. pc -> SRAM addr1 (fetch address)';
  if (isMacroLoad(n) && n.limit === 0.04) {
    return n.fanout >= 60 ? 'B. bank data/addr bus -> SRAM/TCM (64-bank group)'
                          : 'C. bank data/addr bus -> TCM (16-bank group)';
  }
  if (isMacroLoad(n)) return 'D. macro load, other limit';
  if (n.limit >= 1.4) return 'E. high-fanout control net -> mux select';
  return 'F. fanout / capacitance on standard cells';
}

const fam = new Map();
for (const n of nets) {
  const f = family(n);
  let e = fam.get(f);
  if (!e) e = { family: f, nets: 0, pins: 0, fanoutMin: Infinity, fanoutMax: 0, worstSlew: 0, worstSlack: 0, limits: new Set(), drivers: new Set(), examples: [] };
  e.nets++;
  e.pins += n.violatingPins;
  e.fanoutMin = Math.min(e.fanoutMin, n.fanout);
  e.fanoutMax = Math.max(e.fanoutMax, n.fanout);
  e.worstSlew = Math.max(e.worstSlew, n.worstSlew);
  e.worstSlack = Math.min(e.worstSlack, n.worstSlack);
  e.limits.add(n.limit);
  e.drivers.add(n.driverCell);
  if (e.examples.length < 3) e.examples.push(n.net);
  fam.set(f, e);
}

const families = [...fam.values()].sort((a, b) => a.family.localeCompare(b.family));
console.log('| family | nets | violating pins | fanout | drivers | limit | worst slew | worst slack |');
console.log('|---|---:|---:|---|---|---:|---:|---:|');
for (const f of families) {
  console.log(`| ${f.family} | ${f.nets} | ${f.pins} | ${f.fanoutMin}-${f.fanoutMax} | ${[...f.drivers].map(d => d.replace('sky130_fd_sc_hd__', '')).join(', ')} | ${[...f.limits].join(', ')} | ${f.worstSlew} | ${f.worstSlack} |`);
}

// Macro pins vs standard-cell pins.
let macroPins = 0, stdPins = 0;
for (const n of nets) {
  if (isMacroLoad(n)) macroPins += n.violatingPins; else stdPins += n.violatingPins;
}
const byLimit = new Map();
for (const n of nets) {
  const key = `${n.limit}`;
  byLimit.set(key, (byLimit.get(key) || 0) + n.violatingPins);
}

const summary = {
  totals: audit.totals,
  macro_loaded_nets: {
    macro_pins: macroPins,
    std_pins_on_same_nets: stdPins,
    note: 'macro_pins counts violating pins whose net also drives a macro; it includes the std-cell driver pins on those nets.',
  },
  families: families.map(f => ({ ...f, limits: [...f.limits], drivers: [...f.drivers] })),
  by_limit: Object.fromEntries([...byLimit.entries()].sort((a, b) => b[1] - a[1])),
  nets,
};
if (process.argv.includes('--json')) {
  const out = process.argv[process.argv.indexOf('--json') + 1];
  fs.writeFileSync(out, JSON.stringify(summary, null, 2) + '\n');
}
