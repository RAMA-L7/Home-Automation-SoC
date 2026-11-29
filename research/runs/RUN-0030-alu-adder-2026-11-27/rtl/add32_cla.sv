// RUN-0030 variant — hybrid block carry-lookahead adder (combinational).
// Eight 4-bit groups with group generate/propagate and a two-level lookahead
// over the block carries.
module add32 (
  input  wire [31:0] a,
  input  wire [31:0] b,
  input  wire        cin,
  output wire [31:0] s,
  output wire        cout
);

  wire [31:0] p = a ^ b;
  wire [31:0] g = a & b;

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

  assign cb[0] = cin;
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

  generate
    for (i = 0; i < 8; i = i + 1) begin : sumbits
      wire c0 = cb[i];
      wire c1 = g[4*i]   | (p[4*i]   & c0);
      wire c2 = g[4*i+1] | (p[4*i+1] & g[4*i]) |
                (p[4*i+1] & p[4*i] & c0);
      wire c3 = g[4*i+2] | (p[4*i+2] & g[4*i+1]) |
                (p[4*i+2] & p[4*i+1] & g[4*i]) |
                (p[4*i+2] & p[4*i+1] & p[4*i] & c0);
      assign s[4*i]   = p[4*i]   ^ c0;
      assign s[4*i+1] = p[4*i+1] ^ c1;
      assign s[4*i+2] = p[4*i+2] ^ c2;
      assign s[4*i+3] = p[4*i+3] ^ c3;
    end
  endgenerate

  assign cout = cb[8];

endmodule
