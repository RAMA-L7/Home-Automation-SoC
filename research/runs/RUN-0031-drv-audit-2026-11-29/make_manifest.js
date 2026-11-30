#!/usr/bin/env node
/* RUN-0031 — build manifest.json for this run directory (path, bytes, sha256). */
'use strict';
const fs = require('fs');
const path = require('path');
const crypto = require('crypto');

const files = [];
(function walk(dir) {
  for (const e of fs.readdirSync(dir, { withFileTypes: true })) {
    const p = path.join(dir, e.name);
    if (e.isDirectory()) walk(p);
    else if (e.name !== 'manifest.json') files.push(p.split(path.sep).join('/'));
  }
})('.');
files.sort();

const entries = files.map(f => {
  const b = fs.readFileSync(f);
  return { path: f, bytes: b.length, sha256: crypto.createHash('sha256').update(b).digest('hex') };
});

const manifest = {
  run: 'RUN-0031-drv-audit-2026-11-29',
  date_utc: '2026-11-29',
  purpose:
    'Audit the max-slew/max-capacitance violations of the 50 MHz mapped netlist: ' +
    'attribute every violating pin to its driving net, classify the causes, and ' +
    'check the SRAM macro view/integration assumptions.',
  verdict:
    'OPEN (audit complete). 3,002 distinct violating pins on 94 nets. 1,760 are ' +
    'macro addr0/addr1/wmask0 pins against a 0.04 ns limit that no sky130_fd_sc_hd ' +
    'buffer meets even at fanout 1; the rest are unbuffered high-fanout nets. ' +
    'No RTL/SDC/library/netlist change.',
  inputs: {
    'build/sta/has_soc_gate.v': '474922a079f21b1080c3a980bd90fa142ee8d94e9b1e19dcbb18b1b0aaba67bd',
    'logs/design_rules.rpt.gz': '8f521055d721419e2d029a7562796b987c69fe3d0a517fe0cbe51185e3230f7f',
    'constraints/timing_constraints/has_soc.sdc':
      '6abd7b41c262b9d3cb32e7c6beafdf28bd4cf11bec8961e6027c0fabce21c80c',
  },
  tools: {
    opensta: '3.1.0',
    node: process.version.replace(/^v/, ''),
    pdk: 'sky130A volare 0fe599b2afb6708d281543108caf8310912f54af',
    lib: 'sky130_fd_sc_hd__tt_025C_1v80',
    macro_lib: 'sky130_sram_2kbyte_1rw1r_32x512_8_TT_1p8V_25C',
  },
  results: {
    violation_rows: 3083,
    distinct_pins: 3002,
    max_slew_rows: 3002,
    max_capacitance_rows: 81,
    distinct_nets: 94,
    macro_pins: 1760,
    std_pins: 1242,
    unresolved_pins: 0,
    nets_with_fanout_ge_64: 61,
    probe_driver_cells: 7,
    probe_best_case_ns: 0.04,
    probe_best_case_fanout: 1,
    probe_pass_cases: ['buf_16 @1', 'inv_16 @1', 'inv_16 @2'],
    din0_control_slew_ns: 3.3764,
  },
  files: entries,
};

fs.writeFileSync('manifest.json', JSON.stringify(manifest, null, 2) + '\n');
console.log(`files: ${entries.length}`);
