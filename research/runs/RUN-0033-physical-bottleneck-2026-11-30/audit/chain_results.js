#!/usr/bin/env node
/*
 * RUN-0033 Track A — extract the sleeve-versus-repeater-count table from
 * logs/repeater_chain.log.
 *
 * The log contains one report_check_types table per chain build, plus a
 * baseline table. A pin that stops violating simply disappears from the table;
 * that absence is reported as "clean" (<= 0.50 ns), which is the correct
 * reading for a max_slew violation table.
 */
'use strict';
const fs = require('fs');
const path = require('path');

const RUN = path.resolve(__dirname, '..');
const LOG = path.join(RUN, 'logs/repeater_chain.log');
const OUT = path.join(RUN, 'audit/chain_results.json');

const PINS = [
  { tag: 'CH0', pin: 'sram_inst.g_bank[0].u_macro/addr1[8]', k: 4, stageUm: 1272.2 },
  { tag: 'CH1', pin: 'sram_inst.g_bank[0].u_macro/addr1[7]', k: 8, stageUm: 633.5 },
  { tag: 'CH2', pin: 'sram_inst.g_bank[19].u_macro/addr1[8]', k: 16, stageUm: 296.8 },
  { tag: 'CH3', pin: 'sram_inst.g_bank[19].u_macro/addr1[7]', k: 32, stageUm: 147.8 },
];

const norm = (s) => s.replace(/\\/g, '');
const lines = fs.readFileSync(LOG, 'utf8').split(/\r?\n/);

let section = 'baseline';
const sections = { baseline: {} };
for (const line of lines) {
  if (line.startsWith('===== BASELINE')) { section = 'baseline'; sections[section] ??= {}; continue; }
  const h = line.match(/^===== CHAIN REPORT tag=(\S+) k=(\d+)/);
  if (h) { section = h[1]; sections[section] = {}; continue; }
  const m = line.match(/^(\S+)\s+([\d.]+)\s+([\d.]+)\s+(-?[\d.]+)\s+\(VIOLATED\)/);
  if (!m) continue;
  const key = norm(m[1]);
  sections[section][key] = +m[3];
  sections[section].__count = (sections[section].__count || 0) + 1;
}

// baseline values for the four pins, then each chain's result for its own pin
const rows = PINS.map((p) => {
  const base = sections.baseline[p.pin] ?? null;
  const after = Object.prototype.hasOwnProperty.call(sections[p.tag] || {}, p.pin)
    ? sections[p.tag][p.pin]
    : null; // absent => no longer violating
  return {
    tag: p.tag,
    pin: p.pin,
    repeaters: p.k,
    stageUm: p.stageUm,
    baseSlewNs: base,
    afterSlewNs: after,
    afterStatus: after === null ? 'clean (<= 0.50 ns)' : 'violating',
  };
});

const totalBase = sections.baseline.__count ?? null;
const totalAfter = sections.CH3.__count ?? null;
const out = {
  baselineViolatingRows: totalBase,
  finalViolatingRows: totalAfter,
  rows,
  perSectionCounts: Object.fromEntries(
    Object.entries(sections).map(([k, v]) => [k, v.__count ?? 0])
  ),
};
fs.writeFileSync(OUT, JSON.stringify(out, null, 2));
console.log(JSON.stringify(out, null, 2));
