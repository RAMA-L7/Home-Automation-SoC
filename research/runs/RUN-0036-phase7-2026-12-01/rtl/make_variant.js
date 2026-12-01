#!/usr/bin/env node
// Build the RUN-0036 RTL variant from the *tracked* core.
//
// The variant is generated, never hand-edited, so the diff against
// rtl/rtl_top/riscv_core.sv is exactly the comparator change and nothing else.
// Each replacement must match exactly once, or the script fails: if the tracked
// RTL moves, this experiment stops rather than silently testing something else.
const fs = require('fs');
const path = require('path');

const ROOT = path.resolve(__dirname, '../../../..');
const SRC = path.join(ROOT, 'rtl/rtl_top/riscv_core.sv');
const CMP = path.join(__dirname, 'cmp32.sv');
const OUT = path.join(__dirname, 'riscv_core_cmp.sv');

let s = fs.readFileSync(SRC, 'utf8');
const coreSha = require('crypto').createHash('sha256').update(s).digest('hex');

const edits = [
  [
    `  assign cmp_eq  = (rs1_val == rs2_val);\n  assign cmp_lt  = ($signed(rs1_val) < $signed(rs2_val));\n  assign cmp_ltu = (rs1_val < rs2_val);`,
    `  // RUN-0036 candidate: log-depth comparator shared by all comparisons.\n  wire cmp_eq_w, cmp_lt_w, cmp_ltu_w;\n  cmp32 u_branch_cmp (.a(rs1_val), .b(rs2_val),\n                      .eq(cmp_eq_w), .lt(cmp_ltu_w), .lt_s(cmp_lt_w));\n  assign cmp_eq  = cmp_eq_w;\n  assign cmp_lt  = cmp_lt_w;\n  assign cmp_ltu = cmp_ltu_w;`,
  ],
  [
    `  wire [XLEN-1:0] alu_slt = (alu_a_signed < alu_b_signed) ? 32'd1 : 32'd0;\n  wire [XLEN-1:0] alu_sltu = (alu_a < alu_b) ? 32'd1 : 32'd0;`,
    `  // RUN-0036 candidate: same comparison, log-depth (see cmp32).\n  wire alu_eq_w, alu_lt_w, alu_ltu_w;\n  cmp32 u_alu_cmp (.a(alu_a), .b(alu_b),\n                   .eq(alu_eq_w), .lt(alu_ltu_w), .lt_s(alu_lt_w));\n  wire [XLEN-1:0] alu_slt = {31'd0, alu_lt_w};\n  wire [XLEN-1:0] alu_sltu = {31'd0, alu_ltu_w};`,
  ],
];

for (const [from, to] of edits) {
  const hits = s.split(from).length - 1;
  if (hits !== 1) {
    console.error(`variant: expected exactly 1 match, found ${hits} for:\n${from}`);
    process.exit(1);
  }
  s = s.replace(from, to);
}

const cmpText = fs.readFileSync(CMP, 'utf8');
if (/module\s+cmp32/.test(s)) {
  console.error('variant: core already contains cmp32');
  process.exit(1);
}
s = s.trimEnd() + '\n\n' + cmpText;

fs.writeFileSync(OUT, s);
const outSha = require('crypto').createHash('sha256').update(s).digest('hex');
const diffLines = s.split('\n').length;
console.log(`variant=rtl/riscv_core_cmp.sv`);
console.log(`core_source_sha256=${coreSha}`);
console.log(`variant_sha256=${outSha}`);
console.log(`variant_lines=${diffLines}`);
console.log(`edits=2 (branch comparator, ALU comparator); cmp32 appended`);