// RUN-0030 probe — candidate 1: the ripple adder the core has today.
// Registered I/O so the measured path is exactly flop -> adder -> flop.
module adder_ripple (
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

  wire [32:0] sum = {1'b0, a_q} + {1'b0, b_q} + {32'b0, cin_q};

  always @(posedge clk) begin
    s    <= sum[31:0];
    cout <= sum[32];
  end

endmodule
