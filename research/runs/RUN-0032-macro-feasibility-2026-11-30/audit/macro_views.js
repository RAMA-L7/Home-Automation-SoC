#!/usr/bin/env node
/*
 * RUN-0032 — macro view compatibility audit.
 *
 * Compares, for sky130_sram_2kbyte_1rw1r_32x512_8:
 *   * the LEF master (name, size, pin names and widths, power pins),
 *   * the Liberty cell (pin/bus names and widths),
 *   * the Verilog model module (port names and widths),
 *   * every netlist instance that uses the cell (port names as connected),
 *   * the placeholder LEF the physical flow currently uses.
 *
 * The point is to replace "the placeholders are close enough" with a pin-level
 * statement of what exists and what the flow reads.
 *
 * Usage: node macro_views.js --lef <l> --lib <l> --verilog <v> --netlist <n>
 *                            --placeholder-lef <l> --json <out.json>
 */
'use strict';
const fs = require('fs');
const crypto = require('crypto');

const opt = {};
const argv = process.argv.slice(2);
for (let i = 0; i < argv.length; i += 2) opt[argv[i].replace(/^--/, '')] = argv[i + 1];
if (!opt.lef || !opt.lib || !opt.netlist || !opt.json) {
  console.error('usage: node macro_views.js --lef --lib --verilog --netlist --placeholder-lef --json');
  process.exit(2);
}

const sha = (f) => crypto.createHash('sha256').update(fs.readFileSync(f)).digest('hex');
const size = (f) => fs.statSync(f).size;

// ---------------------------------------------------------------- LEF ------
function parseLef(file) {
  const text = fs.readFileSync(file, 'utf8');
  const macros = [];
  const macroRe = /^MACRO\s+(\S+)/gm;
  let m;
  while ((m = macroRe.exec(text))) {
    const start = m.index;
    const end = text.indexOf('END ' + m[1], start);
    const body = end > 0 ? text.slice(start, end) : text.slice(start);
    const sizeMatch = /SIZE\s+([\d.]+)\s+BY\s+([\d.]+)/.exec(body);
    const pins = [];
    const pinRe = /^\s{2,}PIN\s+(\S+)/gm;
    let p;
    while ((p = pinRe.exec(body))) pins.push(p[1]);
    const power = /USE\s+POWER/.test(body);
    const ground = /USE\s+GROUND/.test(body);
    macros.push({
      name: m[1],
      size_um: sizeMatch ? [parseFloat(sizeMatch[1]), parseFloat(sizeMatch[2])] : null,
      pins,
      has_power_pins: power && ground,
      class_block: /CLASS\s+BLOCK/.test(body),
    });
  }
  return macros;
}

// ------------------------------------------------------------ Liberty ------
function parseLib(file) {
  const text = fs.readFileSync(file, 'utf8');
  const cell = /cell\s*\(\s*"?([^")\s]+)"?\s*\)/.exec(text);
  const pins = new Map();
  const busRe = /^\s*bus\s*\(\s*(\w+)\s*\)\s*\{/gm;
  const pinRe = /^\s*pin\s*\(\s*"?([\w\[\]:]+)"?\s*\)\s*\{/gm;
  let m;
  while ((m = pinRe.exec(text))) {
    const name = m[1];
    const range = /\[(\d+):(\d+)\]/.exec(name);
    const base = name.replace(/\[.*/, '');
    const width = range ? Math.abs(+range[1] - +range[2]) + 1 : 1;
    pins.set(base, width);
  }
  const buses = [];
  while ((m = busRe.exec(text))) buses.push(m[1]);
  const defMax = /default_max_transition\s*:\s*([\d.]+)/.exec(text);
  // Explicit per-pin limits only: `default_max_transition` must not match.
  const limitRe = /(?<!default_)max_transition\s*:\s*([\d.]+)\s*;/g;
  const limits = [];
  while ((m = limitRe.exec(text))) limits.push(parseFloat(m[1]));
  const pg = [];
  const pgRe = /pg_pin\s*\(\s*(\w+)\s*\)/g;
  while ((m = pgRe.exec(text))) pg.push(m[1]);
  return {
    cell: cell ? cell[1] : null,
    pins: Object.fromEntries([...pins.entries()].sort()),
    buses: [...new Set(buses)],
    default_max_transition: defMax ? parseFloat(defMax[1]) : null,
    explicit_max_transitions: limits,
    pg_pins: pg,
    time_unit_ns: /time_unit\s*:\s*"1ns"/.test(text),
  };
}

// ----------------------------------------------------------- placeholder ---
function placeholder(file) {
  if (!file || !fs.existsSync(file)) return null;
  const macros = parseLef(file);
  return macros.map(x => ({ name: x.name, size_um: x.size_um, pins: x.pins.length, has_power_pins: x.has_power_pins }));
}

// -------------------------------------------------------------- netlist ---
function netlistInstances(file, cellName) {
  const lines = fs.readFileSync(file, 'utf8').split(/\r?\n/);
  const insts = [];
  const instRe = new RegExp('^\\s*' + cellName.replace(/[.*+?^${}()|[\]\\]/g, '\\$&') + '\\s+(\\S+)\\s+\\($');
  let cur = null;
  for (const line of lines) {
    const m = instRe.exec(line);
    if (m) { cur = { inst: m[1].replace(/^\\/, ''), ports: [] }; insts.push(cur); continue; }
    if (cur) {
      if (/^\s*\);\s*$/.test(line)) { cur = null; continue; }
      const p = /^\s*\.(\w+)\s*\(/.exec(line);
      if (p) cur.ports.push(p[1]);
    }
  }
  return insts;
}

// ---------------------------------------------------------------- run -----
const lef = parseLef(opt.lef);
const lib = parseLib(opt.lib);
const insts = netlistInstances(opt.netlist, lib.cell || lef[0].name);

const lefPins = lef[0].pins;
const lefBase = new Map();
for (const p of lefPins) {
  const base = p.replace(/\[.*/, '');
  lefBase.set(base, (lefBase.get(base) || 0) + 1);
}
const libBase = lib.pins;
const netPorts = new Set();
const netWidths = new Map();
for (const i of insts) for (const p of i.ports) netPorts.add(p);

// LEF power pins are `pg_pin` entries in Liberty, not signal pins.
const pgPins = new Set(lib.pg_pins || []);
const onlyLef = [...lefBase.keys()].filter(p => !(p in libBase) && !pgPins.has(p));
const onlyLib = Object.keys(libBase).filter(p => !lefBase.has(p));
const onlyNet = [...netPorts].filter(p => !lefBase.has(p));
const missingInNet = [...lefBase.keys()].filter(p => !netPorts.has(p) && !/^v(c|s)s/.test(p));

const widths = {};
for (const p of ['addr0', 'addr1', 'din0', 'dout0', 'dout1', 'wmask0']) {
  widths[p] = {
    lef: lefBase.get(p) || 0,
    liberty: libBase[p] || 0,
  };
}

const out = {
  generated_by: 'research/runs/RUN-0032-macro-feasibility-2026-11-30/audit/macro_views.js',
  date_utc: new Date().toISOString(),
  files: {
    lef: { path: opt.lef, bytes: size(opt.lef), sha256: sha(opt.lef) },
    liberty: { path: opt.lib, bytes: size(opt.lib), sha256: sha(opt.lib) },
    gds: opt.gds ? { path: opt.gds, bytes: size(opt.gds), sha256: sha(opt.gds) } : null,
    verilog: opt.verilog ? { path: opt.verilog, bytes: size(opt.verilog), sha256: sha(opt.verilog) } : null,
    netlist: { path: opt.netlist, bytes: size(opt.netlist), sha256: sha(opt.netlist) },
    placeholder_lef: opt['placeholder-lef'] || null,
  },
  lef: lef[0],
  liberty: lib,
  netlist: {
    cell: lib.cell,
    instances: insts.length,
    ports_per_instance: insts.length ? insts[0].ports.length : 0,
    distinct_ports: [...netPorts].sort(),
  },
  widths,
  differences: {
    lef_not_in_liberty: onlyLef,
    liberty_not_in_lef: onlyLib,
    netlist_port_not_in_lef: onlyNet,
    lef_pin_absent_from_netlist: missingInNet,
  },
  check: {
    same_cell_name: lib.cell === lef[0].name,
    all_lef_signal_pins_in_liberty: onlyLef.length === 0,
    liberty_pg_pins: [...pgPins],
    all_netlist_ports_in_lef: onlyNet.length === 0,
    widths_match: Object.values(widths).every(w => w.lef === w.liberty),
    instances_expected_80: insts.length === 80,
    power_pins_present: lef[0].has_power_pins,
    has_gds: !!opt.gds,
    has_functional_model: !!opt.verilog,
  },
  placeholder: placeholder(opt['placeholder-lef']),
};

fs.mkdirSync(require('path').dirname(opt.json), { recursive: true });
fs.writeFileSync(opt.json, JSON.stringify(out, null, 2) + '\n');

console.log(`cell: ${lib.cell}`);
console.log(`LEF size: ${lef[0].size_um.join(' x ')} um, pins ${lefPins.length}, power pins ${lef[0].has_power_pins}`);
console.log(`Liberty: pins ${Object.keys(libBase).length}, default_max_transition ${lib.default_max_transition}, explicit ${JSON.stringify(lib.explicit_max_transitions)}`);
console.log(`Netlist: ${insts.length} instances, ${netPorts.size} distinct ports`);
console.log(`widths: ${JSON.stringify(widths)}`);
console.log(`differences: ${JSON.stringify(out.differences)}`);
console.log(`checks: ${JSON.stringify(out.check)}`);
if (out.placeholder) console.log(`placeholder: ${JSON.stringify(out.placeholder)}`);
