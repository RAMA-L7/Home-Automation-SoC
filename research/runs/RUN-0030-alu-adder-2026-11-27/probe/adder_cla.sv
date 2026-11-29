// RUN-0030 probe — candidate 3: hybrid block carry-lookahead adder.
// Eight 4-bit groups each produce a group generate/propagate, and the eight
// block carries are expanded as a two-level lookahead instead of a chain.
module adder_cla (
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
  wire [31:0] g = a_q & b_q;

  wire [7:0] G, P;
  wire [8:0] cb;

  genvar i;
  generate
    for (i = 0; i < 8; i = i + 1) begin : grp
      assign G[i] = g[4*i+3] |
                    (p[4*i+3] & g[4*i+2]) |
                    (p[4*i+3] & p[4*i+2] & g[4*i+1]) |
                    (p[4*i+3] & p[4*i+2] & p[4*i+1] & g[4*i]);
      assign P[i] = p[4*i+3] & p[4*i+2] & p[4*i+1] & p[4*i];
    end
  endgenerate

  assign cb[0] = cin_q;
  assign cb[1] = G[0] | (P[0] & cb[0]);
  assign cb[2] = G[1] | (P[1] & G[0]) | (P[1] & P[0] & cb[0]);
  assign cb[3] = G[2] | (P[2] & G[1]) | (P[2] & P[1] & G[0]) |
                 (P[2] & P[1] & P[0] & cb[0]);
  assign cb[4] = G[3] | (P[3] & G[2]) | (P[3] & P[2] & G[1]) |
                 (P[3] & P[2] & P[1] & G[0]) | (P[3] & P[2] & P[1] & P[0] & cb[0]);
  assign cb[5] = G[4] | (P[4] & G[3]) | (P[4] & P[3] & G[2]) |
                 (P[4] & P[3] & P[2] & G[1]) | (P[4] & P[3] & P[2] & P[1] & G[0]) |
                 (P[4] & P[3] & P[2] & P[1] & P[0] & cb[0]);
  assign cb[6] = G[5] | (P[5] & G[4]) | (P[5] & P[4] & G[3]) |
                 (P[5] & P[4] & P[3] & G[2]) | (P[5] & P[4] & P[3] & P[2] & G[1]) |
                 (P[5] & P[4] & P[3] & P[2] & P[1] & G[0]) |
                 (P[5] & P[4] & P[3] & P[2] & P[1] & P[0] & cb[0]);
  assign cb[7] = G[6] | (P[6] & G[5]) | (P[6] & P[5] & G[4]) |
                 (P[6] & P[5] & P[4] & G[3]) | (P[6] & P[5] & P[4] & P[3] & G[2]) |
                 (P[6] & P[5] & P[4] & P[3] & P[2] & G[1]) |
                 (P[6] & P[5] & P[4] & P[3] & P[2] & P[1] & G[0]) |
                 (P[6] & P[5] & P[4] & P[3] & P[2] & P[1] & P[0] & cb[0]);
  assign cb[8] = G[7] | (P[7] & G[6]) | (P[7] & P[6] & G[5]) |
                 (P[7] & P[6] & P[5] & G[4]) | (P[7] & P[6] & P[5] & P[4] & G[3]) |
                 (P[7] & P[6] & P[5] & P[4] & P[3] & G[2]) |
                 (P[7] & P[6] & P[5] & P[4] & P[3] & P[2] & G[1]) |
                 (P[7] & P[6] & P[5] & P[4] & P[3] & P[2] & P[1] & G[0]) |
                 (P[7] & P[6] & P[5] & P[4] & P[3] & P[2] & P[1] & P[0] & cb[0]);

  wire [31:0] s_w;
  generate
    for (i = 0; i < 8; i = i + 1) begin : sumbits
      wire c0 = cb[i];
      wire c1 = g[4*i]   | (p[4*i]   & c0);
      wire c2 = g[4*i+1] | (p[4*i+1] & g[4*i]) |
                (p[4*i+1] & p[4*i] & c0);
      wire c3 = g[4*i+2] | (p[4*i+2] & g[4*i+1]) |
                (p[4*i+2] & p[4*i+1] & g[4*i]) |
                (p[4*i+2] & p[4*i+1] & p[4*i] & c0);
      assign s_w[4*i]   = p[4*i]   ^ c0;
      assign s_w[4*i+1] = p[4*i+1] ^ c1;
      assign s_w[4*i+2] = p[4*i+2] ^ c2;
      assign s_w[4*i+3] = p[4*i+3] ^ c3;
    end
  endgenerate

  always @(posedge clk) begin
    s    <= s_w;
    cout <= cb[8];
  end

endmodule
