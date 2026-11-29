// RUN-0030 variant — the arithmetic the core has today, as an explicit module
// so the three candidates are interchangeable. Behaviour: s = a + b + cin.
module add32 (
  input  wire [31:0] a,
  input  wire [31:0] b,
  input  wire        cin,
  output wire [31:0] s,
  output wire        cout
);

  assign {cout, s} = {1'b0, a} + {1'b0, b} + {32'b0, cin};

endmodule
