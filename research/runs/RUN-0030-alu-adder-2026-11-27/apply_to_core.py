"""RUN-0030: install the Kogge-Stone ALU adder into rtl/rtl_top/riscv_core.sv.

Two edits, both inside riscv_core.sv:
  1. alu_add/alu_sub become instances of a local add32 module (sub = a + ~b + 1).
  2. the add32 module (Kogge-Stone, verified in this run) is appended, because
     scripts/eda/run_regression.js compiles riscv_core.sv on its own for the ISA
     test, so the core must not depend on a second file to elaborate.
"""
RUN = 'research/runs/RUN-0030-alu-adder-2026-11-27'
PATH = 'rtl/rtl_top/riscv_core.sv'

OLD = ("  wire [XLEN-1:0] alu_add = alu_a + alu_b;\n"
       "  wire [XLEN-1:0] alu_sub = alu_a - alu_b;\n")

NEW = ("  // The two ALU adders are explicit add32 instances (RUN-0030).  A ripple\n"
       "  // carry chain was 9.10 ns of the 21.00 ns pc -> ALU -> exception -> pc_next\n"
       "  // loop; the parallel-prefix adder below is the same function with\n"
       "  // log-depth carries.  SUB is a + ~b + 1 on the same module, which is\n"
       "  // exactly `a - b`.\n"
       "  wire [XLEN-1:0] alu_add, alu_sub;\n"
       "  add32 u_alu_add (.a(alu_a), .b(alu_b),  .cin(1'b0), .s(alu_add), .cout());\n"
       "  add32 u_alu_sub (.a(alu_a), .b(~alu_b), .cin(1'b1), .s(alu_sub), .cout());\n")

core = open(PATH, encoding='utf8').read()
assert core.count(OLD) == 1, 'alu_add/alu_sub pattern not found exactly once'
assert 'module add32' not in core, 'add32 already installed'

adder = open('%s/rtl/add32_ks.sv' % RUN, encoding='utf8').read()
core = core.replace(OLD, NEW)
core = core.rstrip('\n') + '\n'
core += ('\n'
         '//------------------------------------------------------------------------------\n'
         '// RUN-0030 — 32-bit Kogge-Stone parallel-prefix adder used by the ALU.\n'
         '// Verified by the adder probe (12,017 checks), tb_alu_arith.v and the full\n'
         '// regression; see research/runs/RUN-0030-alu-adder-2026-11-27/.\n'
         '//------------------------------------------------------------------------------\n')
core += adder
open(PATH, 'w', encoding='utf8', newline='\n').write(core)
print('installed: %d lines, add32 refs %d' % (core.count('\n') + 1, core.count('add32')))
