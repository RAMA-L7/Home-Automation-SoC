"""RUN-0030: make the operand registers observable so the STA path is
flop -> adder -> flop instead of port -> adder -> flop.

Yosys folded the operand flops away when their only consumer was the output
register, so the probe was timing the input ports (with their 5 ns input delay)
rather than the adder itself. Exposing the registered operands keeps them.
"""
import re

for kind in ('ripple', 'ks', 'cla'):
    p = 'research/runs/RUN-0030-alu-adder-2026-11-27/probe/adder_%s.sv' % kind
    s = open(p, encoding='utf8').read()

    s = s.replace(
        "  output reg  [31:0] s,\n  output reg         cout\n);",
        "  output reg  [31:0] s,\n  output reg         cout,\n"
        "  output wire [31:0] a_q_o,\n  output wire [31:0] b_q_o,\n"
        "  output wire        cin_q_o\n);")

    s = s.replace(
        "  reg [31:0] a_q, b_q;\n  reg        cin_q;",
        "  reg [31:0] a_q, b_q;\n  reg        cin_q;\n"
        "  assign a_q_o   = a_q;\n  assign b_q_o   = b_q;\n"
        "  assign cin_q_o = cin_q;")

    open(p, 'w', encoding='utf8', newline='\n').write(s)
    assert 'a_q_o' in s and s.count('a_q_o') >= 2, kind
    print('%s patched' % kind)
