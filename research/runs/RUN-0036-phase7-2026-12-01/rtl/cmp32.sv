// RUN-0036 RTL candidate — shared log-depth comparator.
//
// The tracked riscv_core writes every comparison behaviourally
// (`$signed(a) < $signed(b)`, `a < b`, `a == b`). ABC maps each of those to a
// serial borrow chain, which is what the post-CTS critical path shows: ~32
// alternating a21oi/o21ai stages after the (already parallel-prefix) adder.
//
// This module keeps the same functions but derives less-than from the sign of a
// subtraction, using the core's existing add32 (Kogge-Stone) so depth is
// logarithmic instead of linear. No behaviour changes: `lt` is the unsigned
// comparison, `lt_s` the signed one, `eq` equality.
//
// add32 is defined in riscv_core.sv; this file is compiled next to it and is
// appended verbatim into the core variant by make_variant.js.
module cmp32 (
  input  wire [31:0] a,
  input  wire [31:0] b,
  output wire        eq,
  output wire        lt,     // unsigned: a < b
  output wire        lt_s    // signed:   a < b
);

  // Unsigned a < b  <=>  borrow out of (a - b)  <=>  ~cout(a + ~b + 1).
  wire [31:0] diff_u;
  wire        cout_u;
  add32 u_cmp_u (.a(a), .b(~b), .cin(1'b1), .s(diff_u), .cout(cout_u));

  // Signed comparison is unsigned comparison after flipping the sign bits.
  wire [31:0] a_s  = {~a[31], a[30:0]};
  wire [31:0] b_s  = {~b[31], b[30:0]};
  wire [31:0] diff_s;
  wire        cout_s;
  add32 u_cmp_s (.a(a_s), .b(~b_s), .cin(1'b1), .s(diff_s), .cout(cout_s));

  assign eq   = ~|(a ^ b);
  assign lt   = ~cout_u;
  assign lt_s = ~cout_s;

endmodule