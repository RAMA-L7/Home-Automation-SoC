#!/usr/bin/env node
// Build the second RUN-0036 RTL variant: log-depth divider magnitude negation.
//
// The post-repair path classes put the worst cone on
//   ir -> register-file read mux -> div_a_mag (two's-complement negate)
//   -> div_dividend flop
// with 82 stages (32 of them inserted buffers). The tracked RTL writes the
// negate as `-rs1_val`, which ABC maps to a serial borrow chain. This variant
// keeps the exact function (`-x == ~x + 1`) but uses the core's Kogge-Stone
// add32, so the negate is log depth. No latency, state or contract change.
const fs = require('fs');
const path = require('path');

const ROOT = path.resolve(__dirname, '../../../..');
const SRC = path.join(ROOT, 'rtl/rtl_top/riscv_core.sv');
const OUT = path.join(__dirname, 'riscv_core_divneg.sv');

let s = fs.readFileSync(SRC, 'utf8');
const coreSha = require('crypto').createHash('sha256').update(s).digest('hex');

const from = `  wire [XLEN-1:0] div_a_mag = (!funct3[0] && rs1_val[XLEN-1]) ? -rs1_val : rs1_val;
  wire [XLEN-1:0] div_b_mag = (!funct3[0] && rs2_val[XLEN-1]) ? -rs2_val : rs2_val;`;

const to = `  // RUN-0036 candidate: the magnitude negate is ~x + 1 on the existing
  // Kogge-Stone adder instead of an ABC serial borrow chain. Same function,
  // same cycle, same latency; only the carry structure changes.
  wire [XLEN-1:0] div_a_neg, div_b_neg;
  wire            div_a_neg_c, div_b_neg_c;
  add32 u_div_a_neg (.a(~rs1_val), .b(32'd0), .cin(1'b1),
                     .s(div_a_neg), .cout(div_a_neg_c));
  add32 u_div_b_neg (.a(~rs2_val), .b(32'd0), .cin(1'b1),
                     .s(div_b_neg), .cout(div_b_neg_c));
  wire [XLEN-1:0] div_a_mag = (!funct3[0] && rs1_val[XLEN-1]) ? div_a_neg : rs1_val;
  wire [XLEN-1:0] div_b_mag = (!funct3[0] && rs2_val[XLEN-1]) ? div_b_neg : rs2_val;`;

const hits = s.split(from).length - 1;
if (hits !== 1) {
  console.error(`variant: expected exactly 1 match, found ${hits}`);
  process.exit(1);
}
s = s.replace(from, to);
fs.writeFileSync(OUT, s);
const outSha = require('crypto').createHash('sha256').update(s).digest('hex');
console.log(`variant=rtl/riscv_core_divneg.sv`);
console.log(`core_source_sha256=${coreSha}`);
console.log(`variant_sha256=${outSha}`);
console.log('edits=1 (divider magnitude negation); latency and state unchanged');
console.log('latency_change=none');