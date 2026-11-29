// RUN-0030 variant — 32-bit Kogge-Stone parallel-prefix adder (combinational).
// Node i is bit i; bit 0's generate absorbs cin, so after the five prefix
// stages node i carries the generate over bits [0..i], i.e. the carry out of
// bit i. The carry into bit i is node i-1's generate (cin for bit 0).
module add32 (
  input  wire [31:0] a,
  input  wire [31:0] b,
  input  wire        cin,
  output wire [31:0] s,
  output wire        cout
);

  wire [31:0] p = a ^ b;
  wire [31:0] g0;

  assign g0[0] = (a[0] & b[0]) | (p[0] & cin);

  genvar i;
  generate
    for (i = 1; i < 32; i = i + 1) begin : gbit
      assign g0[i] = a[i] & b[i];
    end
  endgenerate

  wire [31:0] g1, p1, g2, p2, g3, p3, g4, p4, g5, p5;

  generate
    for (i = 0; i < 32; i = i + 1) begin : st1
      if (i >= 1) begin : on
        assign g1[i] = g0[i] | (p[i] & g0[i-1]);
        assign p1[i] = p[i] & p[i-1];
      end else begin : off
        assign g1[i] = g0[i];
        assign p1[i] = p[i];
      end
    end

    for (i = 0; i < 32; i = i + 1) begin : st2
      if (i >= 2) begin : on
        assign g2[i] = g1[i] | (p1[i] & g1[i-2]);
        assign p2[i] = p1[i] & p1[i-2];
      end else begin : off
        assign g2[i] = g1[i];
        assign p2[i] = p1[i];
      end
    end

    for (i = 0; i < 32; i = i + 1) begin : st3
      if (i >= 4) begin : on
        assign g3[i] = g2[i] | (p2[i] & g2[i-4]);
        assign p3[i] = p2[i] & p2[i-4];
      end else begin : off
        assign g3[i] = g2[i];
        assign p3[i] = p2[i];
      end
    end

    for (i = 0; i < 32; i = i + 1) begin : st4
      if (i >= 8) begin : on
        assign g4[i] = g3[i] | (p3[i] & g3[i-8]);
        assign p4[i] = p3[i] & p3[i-8];
      end else begin : off
        assign g4[i] = g3[i];
        assign p4[i] = p3[i];
      end
    end

    for (i = 0; i < 32; i = i + 1) begin : st5
      if (i >= 16) begin : on
        assign g5[i] = g4[i] | (p4[i] & g4[i-16]);
        assign p5[i] = p4[i] & p4[i-16];
      end else begin : off
        assign g5[i] = g4[i];
        assign p5[i] = p4[i];
      end
    end
  endgenerate

  wire [31:0] carry;
  assign carry[0] = cin;
  generate
    for (i = 1; i < 32; i = i + 1) begin : cbit
      assign carry[i] = g5[i-1];
    end
  endgenerate

  assign s    = p ^ carry;
  assign cout = g5[31];

endmodule
