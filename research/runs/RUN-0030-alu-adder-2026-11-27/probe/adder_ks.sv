// RUN-0030 probe — candidate 2: 32-bit Kogge-Stone parallel-prefix adder.
//
// Node i is bit i. Bit 0's generate absorbs the carry-in, so the five prefix
// stages (distances 1,2,4,8,16) give node i the generate over bits [0..i] for
// every i, which is exactly the carry out of bit i. The carry into bit i is
// therefore node i-1's generate (and `cin` for bit 0).
module adder_ks (
  input  wire        clk,
  input  wire [31:0] a,
  input  wire [31:0] b,
  input  wire        cin,
  output reg  [31:0] s,
  output reg         cout,
  output wire [31:0] a_q_o,
  output wire [31:0] b_q_o,
  output wire        cin_q_o
);

  reg [31:0] a_q, b_q;
  reg        cin_q;
  assign a_q_o   = a_q;
  assign b_q_o   = b_q;
  assign cin_q_o = cin_q;
  always @(posedge clk) begin
    a_q   <= a;
    b_q   <= b;
    cin_q <= cin;
  end

  wire [31:0] p = a_q ^ b_q;
  wire [31:0] g0;

  assign g0[0] = (a_q[0] & b_q[0]) | (p[0] & cin_q);

  genvar i;
  generate
    for (i = 1; i < 32; i = i + 1) begin : gbit
      assign g0[i] = a_q[i] & b_q[i];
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
  assign carry[0] = cin_q;
  generate
    for (i = 1; i < 32; i = i + 1) begin : cbit
      assign carry[i] = g5[i-1];
    end
  endgenerate

  assign s    = p ^ carry;
  assign cout = g5[31];

endmodule
