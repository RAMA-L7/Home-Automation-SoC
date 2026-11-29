"""RUN-0030: build one riscv_core variant per candidate adder.

Each variant replaces exactly the two arithmetic wires

    wire [XLEN-1:0] alu_add = alu_a + alu_b;
    wire [XLEN-1:0] alu_sub = alu_a - alu_b;

with two instances of the same `add32` module (sub uses ~b and cin=1), and
appends that module definition so the file remains self-contained. Nothing else
in the core changes.
"""
import os

RUN = 'research/runs/RUN-0030-alu-adder-2026-11-27'
SRC = 'rtl/rtl_top/riscv_core.sv'

OLD = ("  wire [XLEN-1:0] alu_add = alu_a + alu_b;\n"
       "  wire [XLEN-1:0] alu_sub = alu_a - alu_b;\n")

NEW = ("  // RUN-0030 variant: the ALU adder is an explicit add32 instance.  SUB is\n"
       "  // a + ~b + 1 on the same module, which is the same function as `a - b`.\n"
       "  wire [XLEN-1:0] alu_add, alu_sub;\n"
       "  add32 u_alu_add (.a(alu_a), .b(alu_b), .cin(1'b0), .s(alu_add), .cout());\n"
       "  add32 u_alu_sub (.a(alu_a), .b(~alu_b), .cin(1'b1), .s(alu_sub), .cout());\n")

os.makedirs(RUN + '/variant', exist_ok=True)
core = open(SRC, encoding='utf8').read()
assert core.count(OLD) == 1, 'expected exactly one alu_add/alu_sub pair'

for kind in ('ripple', 'ks', 'cla'):
    adder = open('%s/rtl/add32_%s.sv' % (RUN, kind), encoding='utf8').read()
    out = core.replace(OLD, NEW)
    out += '\n//------------------------------------------------------------------------------\n'
    out += '// RUN-0030 candidate adder (%s), appended so the variant is self-contained.\n' % kind
    out += '//------------------------------------------------------------------------------\n'
    out += adder
    path = '%s/variant/riscv_core_%s.sv' % (RUN, kind)
    open(path, 'w', encoding='utf8', newline='\n').write(out)
    print('%s: %d lines, add32 refs %d' % (path, out.count(chr(10)) + 1, out.count('add32')))
