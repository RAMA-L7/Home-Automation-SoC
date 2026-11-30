#!/usr/bin/env node
/*
 * RUN-0031 — electrical design-rule audit.
 *
 * Joins the OpenSTA design-rule report (report_check_types -violators, produced
 * by scripts/sta/has_soc_path_analysis.tcl) with the mapped gate netlist, so
 * every violating pin is attributed to:
 *
 *   * the bit-level net that actually drives it,
 *   * that net's fanout (load pin count, bit-accurate, assign aliases folded),
 *   * the cell type and instance of its driver,
 *   * the library limit and measured slew from the report.
 *
 * The report gives per-pin numbers; the netlist gives topology. Neither alone
 * says whether a violation is "too much logic", "one net with 80 macro pins",
 * or "a library limit no driver can meet".
 *
 * Usage:
 *   node audit_drvs.js --netlist <has_soc_gate.v> --report <design_rules.rpt>
 *                      [--std-lib <sky130_fd_sc_hd lib>] [--macro-lib <sram lib>]
 *                      --json <out.json>
 */
'use strict';
const fs = require('fs');
const zlib = require('zlib');
const path = require('path');

function args() {
  const a = {};
  const v = process.argv.slice(2);
  for (let i = 0; i < v.length; i += 2) a[v[i].replace(/^--/, '')] = v[i + 1];
  return a;
}
const opt = args();
for (const k of ['netlist', 'report', 'json']) {
  if (!opt[k]) { console.error(`missing --${k}`); process.exit(2); }
}

// ---------------------------------------------------------------- liberty ---
// Cell -> pin -> direction, parsed from the two libs the STA gate reads.
function parseLib(file, cellPins) {
  if (!file || !fs.existsSync(file)) return;
  const lines = fs.readFileSync(file, 'utf8').split(/\r?\n/);
  let cell = null, pin = null;
  const cellRe = /^\s*cell \("([^"]+)"\) \{/;
  const pinRe = /^\s*pin \("([^"]+)"\) \{/;
  const dirRe = /^\s*direction : "(input|output|inout)";/;
  for (const line of lines) {
    let m;
    if ((m = cellRe.exec(line))) { cell = m[1]; pin = null; cellPins.set(cell, new Map()); continue; }
    if (cell && (m = pinRe.exec(line))) { pin = m[1]; continue; }
    if (cell && pin && (m = dirRe.exec(line))) {
      const p = cellPins.get(cell);
      if (p) p.set(pin, m[1]);
      pin = null;
    }
  }
}

// ---------------------------------------------------------------- netlist ---
// Bit-level net ids. A net id is "<name>[<bit>]" for buses and "<name>" for
// scalars, matching the names OpenSTA prints in the report.
function expandRef(expr) {
  // Returns [{name, bit}] MSB-first for the written expression.
  const out = [];
  const s = expr.trim();
  if (s.startsWith('{')) return null; // handled by caller
  const bus = /^\\([^\s]+)\s*\[(\d+):(\d+)\]$/.exec(s);
  if (bus) {
    const hi = +bus[2], lo = +bus[3];
    const step = hi >= lo ? -1 : 1;
    for (let b = hi; ; b += step) {
      out.push({ name: bus[1], bit: b });
      if (b === lo) break;
    }
    return out;
  }
  const one = /^\\([^\s]+)\s*\[(\d+)\]$/.exec(s);
  if (one) return [{ name: one[1], bit: +one[2] }];
  const scalar = /^\\([^\s]+)$/.exec(s);
  if (scalar) return [{ name: scalar[1], bit: null }];
  const plainBus = /^([A-Za-z_][\w$]*)\s*\[(\d+)\]$/.exec(s);
  if (plainBus) return [{ name: plainBus[1], bit: +plainBus[2] }];
  const plain = /^([A-Za-z_][\w$]*)$/.exec(s);
  if (plain) return [{ name: plain[1], bit: null }];
  return null; // constant or unsupported
}

function splitTopLevel(s) {
  // Split concatenation body on top-level commas.
  const parts = [];
  let depth = 0, cur = '';
  for (const ch of s) {
    if (ch === '{') depth++;
    if (ch === '}') depth--;
    if (ch === ',' && depth === 0) { parts.push(cur); cur = ''; continue; }
    cur += ch;
  }
  if (cur.trim() !== '') parts.push(cur);
  return parts.map(p => p.trim());
}

function exprBits(expr) {
  const s = expr.trim();
  if (s.startsWith('{') && s.endsWith('}')) {
    const body = s.slice(1, -1);
    const bits = [];
    for (const part of splitTopLevel(body)) {
      const r = expandRef(part);
      if (r) bits.push(...r);
      else bits.push(null); // constant
    }
    return bits;
  }
  return expandRef(s);
}

const netId = (b) => b.bit === null ? b.name : `${b.name}[${b.bit}]`;

function parseNetlist(file) {
  const lines = fs.readFileSync(file, 'utf8').split(/\r?\n/);
  const conns = [];      // {cell, inst, port, bit, net}
  const assigns = [];     // [lhsNet, rhsNet]
  let inst = null, cell = null;
  const instRe = /^ {2}([A-Za-z_][\w$]*)\s+(\S+)\s+\($/;
  const portRe = /^\s*\.([A-Za-z_]\w*)\s*\((.*)\)\s*,?\s*$/;
  const assignRe = /^\s*assign\s+(.+?)\s*=\s*(.+?)\s*;\s*$/;
  for (const line of lines) {
    let m;
    if (inst === null && (m = assignRe.exec(line))) {
      const l = exprBits(m[1]), r = exprBits(m[2]);
      if (l && r && l.length === 1 && r.length === 1 && l[0] && r[0]) {
        assigns.push([netId(l[0]), netId(r[0])]);
      }
      continue;
    }
    if (inst === null && (m = instRe.exec(line))) {
      cell = m[1];
      // Escaped identifiers carry a leading backslash in the netlist but not in
      // the STA report (e.g. \\sram_inst.g_bank[0].u_macro).
      inst = m[2].replace(/^\\/, '');
      continue;
    }
    if (inst !== null) {
      if (/^\s*\);\s*$/.test(line)) { inst = null; cell = null; continue; }
      if ((m = portRe.exec(line))) {
        const port = m[1];
        const bits = exprBits(m[2]);
        if (!bits) continue;
        // Written MSB-first; port bit index is LSB-first.
        const w = bits.length;
        for (let i = 0; i < w; i++) {
          const b = bits[i];
          if (!b) continue;
          conns.push({ cell, inst, port, bit: w - 1 - i, net: netId(b) });
        }
      }
    }
  }
  return { conns, assigns };
}

// ------------------------------------------------------------ union-find ---
function makeUF() {
  const p = new Map();
  const find = x => {
    if (!p.has(x)) p.set(x, x);
    let r = x;
    while (p.get(r) !== r) r = p.get(r);
    while (p.get(x) !== r) { const n = p.get(x); p.set(x, r); x = n; }
    return r;
  };
  const union = (a, b) => {
    const ra = find(a), rb = find(b);
    if (ra !== rb) p.set(ra, rb);
  };
  return { find, union };
}

// ------------------------------------------------------------------ report ---
function parseReport(file) {
  let text;
  if (file.endsWith('.gz')) text = zlib.gunzipSync(fs.readFileSync(file)).toString('utf8');
  else text = fs.readFileSync(file, 'utf8');
  const rows = [];
  let kind = null;
  for (const line of text.split(/\r?\n/)) {
    if (/^max slew/.test(line)) { kind = 'max_slew'; continue; }
    if (/^max capac/.test(line)) { kind = 'max_capacitance'; continue; }
    if (/^max fanout/.test(line)) { kind = 'max_fanout'; continue; }
    const m = /^(\S+)\s+([\d.]+)\s+([\d.]+)\s+(-?[\d.]+)\s+\(VIOLATED\)/.exec(line);
    if (m && kind) {
      rows.push({ kind, pin: m[1], limit: +m[2], value: +m[3], slack: +m[4] });
    }
  }
  return rows;
}

// -------------------------------------------------------------------- main ---
const cellPins = new Map();
parseLib(opt['std-lib'], cellPins);
parseLib(opt['macro-lib'], cellPins);

const { conns, assigns } = parseNetlist(opt.netlist);
const rows = parseReport(opt.report);

// Net -> connections, with assign aliases folded through union-find.
const uf = makeUF();
for (const [a, b] of assigns) uf.union(a, b);

const loads = new Map();   // canonical net -> {cells: Map(cell -> count), pins: [...]}
const drivers = new Map(); // canonical net -> {cell, inst, port}
for (const c of conns) {
  const key = uf.find(c.net);
  let e = loads.get(key);
  if (!e) { e = { pins: [], cells: new Map() }; loads.set(key, e); }
  e.pins.push(c);
  e.cells.set(c.cell, (e.cells.get(c.cell) || 0) + 1);
  const dir = cellPins.get(c.cell) && cellPins.get(c.cell).get(c.port);
  if (dir === 'output' && !drivers.has(key)) {
    drivers.set(key, { cell: c.cell, inst: c.inst, port: c.port });
  }
}

// Attribute each violating pin to its net.
const byNet = new Map();
let unresolved = 0;
for (const r of rows) {
  const m = /^(.*)\/([A-Za-z_]\w*)\[(\d+)\]$/.exec(r.pin) || /^(.*)\/([A-Za-z_]\w*)$/.exec(r.pin);
  if (!m) { unresolved++; continue; }
  const inst = m[1];
  const port = m[2];
  const bit = m[3] !== undefined ? +m[3] : 0;
  const hit = conns.find(c => c.inst === inst && c.port === port && c.bit === bit);
  if (!hit) { unresolved++; continue; }
  const key = uf.find(hit.net);
  let e = byNet.get(key);
  if (!e) {
    e = { net: hit.net, violating: 0, pins: [], maxSlack: 0, kinds: new Set(), limit: r.limit, maxValue: 0 };
    byNet.set(key, e);
  }
  e.violating++;
  e.pins.push(r.pin);
  e.kinds.add(r.kind);
  if (r.slack < e.maxSlack) e.maxSlack = r.slack;
  if (r.value > e.maxValue) e.maxValue = r.value;
  // limits can differ per pin on the same net; keep the tightest
  if (r.limit < e.limit) e.limit = r.limit;
}

const cluster = [];
for (const e of byNet.values()) {
  const l = loads.get(uf.find(e.net)) || { pins: [], cells: new Map() };
  const d = drivers.get(uf.find(e.net));
  const cellCounts = {};
  for (const [c, n] of l.cells) cellCounts[c] = n;
  cluster.push({
    net: e.net,
    violatingPins: e.violating,
    fanout: l.pins.length,
    driverCell: d ? d.cell : null,
    driverInstance: d ? `${d.inst}/${d.port}` : null,
    limit: e.limit,
    worstSlew: e.maxValue,
    worstSlack: e.maxSlack,
    kinds: [...e.kinds],
    loadCellMix: cellCounts,
    samplePins: e.pins.slice(0, 3),
  });
}
cluster.sort((a, b) => b.violatingPins - a.violatingPins || a.worstSlack - b.worstSlack);

// Aggregate by (driver cell, load cell, limit) to describe the classes.
const classes = new Map();
for (const c of cluster) {
  const loadCell = Object.entries(c.loadCellMix).sort((x, y) => y[1] - x[1])[0];
  const key = `${c.driverCell || '?'} -> ${loadCell ? loadCell[0] : '?'} @${c.limit}`;
  let e = classes.get(key);
  if (!e) { e = { key, nets: 0, pins: 0, worstSlew: 0, worstSlack: 0, fanoutMax: 0, fanoutMin: Infinity }; classes.set(key, e); }
  e.nets++;
  e.pins += c.violatingPins;
  e.worstSlew = Math.max(e.worstSlew, c.worstSlew);
  e.worstSlack = Math.min(e.worstSlack, c.worstSlack);
  e.fanoutMax = Math.max(e.fanoutMax, c.fanout);
  e.fanoutMin = Math.min(e.fanoutMin, c.fanout);
}

const out = {
  generated_by: 'research/runs/RUN-0031-drv-audit-2026-11-29/audit/audit_drvs.js',
  inputs: {
    netlist: opt.netlist,
    netlist_sha256: require('crypto').createHash('sha256').update(fs.readFileSync(opt.netlist)).digest('hex'),
    report: opt.report,
    std_lib: opt['std-lib'] || null,
    macro_lib: opt['macro-lib'] || null,
  },
  totals: {
    violating_pins: rows.length,
    by_kind: rows.reduce((a, r) => (a[r.kind] = (a[r.kind] || 0) + 1, a), {}),
    attributed_pins: rows.length - unresolved,
    unresolved_pins: unresolved,
    distinct_nets: cluster.length,
    instances_in_netlist: new Set(conns.map(c => c.inst)).size,
    connections: conns.length,
    assign_aliases: assigns.length,
  },
  classes: [...classes.values()].sort((a, b) => b.pins - a.pins),
  nets: cluster,
};
fs.mkdirSync(path.dirname(opt.json), { recursive: true });
fs.writeFileSync(opt.json, JSON.stringify(out, null, 2) + '\n');

console.log(`violating pins      : ${out.totals.violating_pins} (${JSON.stringify(out.totals.by_kind)})`);
console.log(`attributed to nets  : ${out.totals.attributed_pins}, unresolved ${out.totals.unresolved_pins}`);
console.log(`distinct nets       : ${out.totals.distinct_nets}`);
console.log('\nclasses:');
for (const c of out.classes) {
  console.log(`  ${String(c.pins).padStart(4)} pins  ${String(c.nets).padStart(3)} nets  fanout ${c.fanoutMin}-${c.fanoutMax}  worst slew ${c.worstSlew}  ${c.key}`);
}
console.log('\ntop nets:');
for (const n of cluster.slice(0, 15)) {
  console.log(`  ${String(n.violatingPins).padStart(4)} pins  fanout ${String(n.fanout).padStart(3)}  ${n.net}  <- ${n.driverCell || '?'} ${n.driverInstance || ''}  slew ${n.worstSlew} / limit ${n.limit}`);
}
