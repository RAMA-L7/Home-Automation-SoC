#!/usr/bin/env node
/*
 * RUN-0033 Track A — join driver-to-pin distance with measured macro-pin slew.
 *
 * Inputs (both committed / regenerable evidence):
 *   physical/loc1/macro_locality.csv   from 01_macro_locality.tcl
 *   ../RUN-0032.../logs/repair.log     post-repair report_check_types table
 *
 * The log names pins without DEF escaping (`sram_inst.g_bank[0].u_macro/addr1[8]`);
 * the CSV carries DEF-escaped instance names (`sram_inst.g_bank\[0\].u_macro`).
 * Normalising both by stripping backslashes gives the join key.
 *
 * Output: stdout + physical/loc1/slew_vs_distance.json
 */
'use strict';
const fs = require('fs');
const path = require('path');

const RUN = path.resolve(__dirname, '..');
const CSV = path.join(RUN, 'audit/macro_locality.csv');
const LOG = path.resolve(RUN, '../RUN-0032-macro-feasibility-2026-11-30/logs/repair.log');
const OUT = path.join(RUN, 'audit/slew_vs_distance.json');

const norm = (s) => s.replace(/\\/g, '');

// ---- 1. read distance CSV -------------------------------------------------
const csv = fs.readFileSync(CSV, 'utf8').trim().split(/\r?\n/);
const header = csv.shift().split(',');
const rows = new Map();
for (const line of csv) {
  const f = line.split(',');
  const rec = {};
  header.forEach((h, i) => (rec[h] = f[i]));
  rows.set(norm(rec.macro) + '/' + rec.pin, rec);
}

// ---- 2. read the post-repair violation table ------------------------------
const log = fs.readFileSync(LOG, 'utf8').split(/\r?\n/);
const start = log.findIndex((l) => l.startsWith('REPAIR: after counts'));
if (start < 0) throw new Error('no post-repair section in repair.log');
const viol = new Map();
let table = false;
for (let i = start; i < log.length; i++) {
  const l = log[i];
  if (l.trim() === 'max slew') { table = true; continue; }
  if (!table) continue;
  const m = l.match(/^(\S+)\s+([\d.]+)\s+([\d.]+)\s+(-?[\d.]+)\s+\(VIOLATED\)/);
  if (m) viol.set(norm(m[1]), { limit: +m[2], slew: +m[3], slack: +m[4] });
}

// ---- 3. join --------------------------------------------------------------
const classOf = (pin) => pin.replace(/\[\d+\]$/, '');
const macroRecs = [...rows.entries()].filter(([k]) => k.includes('u_macro/'));
const joined = macroRecs.map(([k, r]) => {
  const v = viol.get(k);
  const cls = classOf(r.pin);
  return {
    pin: k,
    cls,
    dist: +r.dist_um,
    dx: +r.dx_um,
    dy: +r.dy_um,
    driver: r.driver,
    driverMaster: r.driver_master,
    slew: v ? v.slew : null,
    limit: v ? v.limit : null,
  };
});

const stats = (xs) => {
  if (!xs.length) return null;
  const s = [...xs].sort((a, b) => a - b);
  const at = (p) => s[Math.min(s.length - 1, Math.floor((s.length - 1) * p))];
  const mean = s.reduce((a, b) => a + b, 0) / s.length;
  return { n: s.length, min: +s[0].toFixed(1), median: +at(0.5).toFixed(1), p90: +at(0.9).toFixed(1), max: +s.at(-1).toFixed(1), mean: +mean.toFixed(1) };
};

const violRecs = joined.filter((r) => r.slew !== null);
const okRecs = joined.filter((r) => r.slew === null);

const pearson = (xs, ys) => {
  const n = xs.length;
  if (n < 3) return null;
  const mx = xs.reduce((a, b) => a + b, 0) / n;
  const my = ys.reduce((a, b) => a + b, 0) / n;
  let num = 0, dx = 0, dy = 0;
  for (let i = 0; i < n; i++) {
    num += (xs[i] - mx) * (ys[i] - my);
    dx += (xs[i] - mx) ** 2;
    dy += (ys[i] - my) ** 2;
  }
  return +(num / Math.sqrt(dx * dy)).toFixed(3);
};

const byClass = {};
for (const r of joined) {
  byClass[r.cls] ??= { all: [], viol: [], ok: [] };
  byClass[r.cls].all.push(r.dist);
  (r.slew !== null ? byClass[r.cls].viol : byClass[r.cls].ok).push(r.dist);
}

const summary = {
  generated: new Date().toISOString(),
  inputs: { csv: CSV, log: LOG },
  macroInputPins: joined.length,
  macroInputPinsViolating: violRecs.length,
  macroInputPinsWithMeasuredRow: joined.length,
  distanceAll: stats(joined.map((r) => r.dist)),
  distanceViolating: stats(violRecs.map((r) => r.dist)),
  distanceClean: stats(okRecs.map((r) => r.dist)),
  pearsonDistanceSlew: pearson(violRecs.map((r) => r.dist), violRecs.map((r) => r.slew)),
  byClass: {},
  worst: violRecs.sort((a, b) => b.slew - a.slew).slice(0, 20),
};
for (const [c, v] of Object.entries(byClass)) {
  summary.byClass[c] = {
    pins: v.all.length,
    violating: v.viol.length,
    distAll: stats(v.all),
    distViolating: stats(v.viol),
    distClean: stats(v.ok),
  };
}

// Violation rate as a function of driver distance: does locality predict failure?
const buckets = [[0, 500], [500, 1000], [1000, 2000], [2000, 4000], [4000, 9000]];
summary.distanceBuckets = buckets.map(([lo, hi]) => {
  const inB = joined.filter((r) => r.dist >= lo && r.dist < hi);
  const bad = inB.filter((r) => r.slew !== null).length;
  return { lo, hi, pins: inB.length, violating: bad, ratePct: inB.length ? +((100 * bad) / inB.length).toFixed(1) : null };
});

fs.writeFileSync(OUT, JSON.stringify(summary, null, 2));
console.log(JSON.stringify(summary, null, 2));
