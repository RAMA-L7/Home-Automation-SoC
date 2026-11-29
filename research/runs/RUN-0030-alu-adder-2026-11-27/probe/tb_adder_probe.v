// RUN-0030 — functional check of every candidate adder before any of them is
// allowed near the core. Each candidate is instantiated under the same test and
// compared against a 33-bit reference for the same operands.
`timescale 1ns/1ps

module tb_adder_probe;

  reg clk = 0;
  always #5 clk = ~clk;

  reg  [31:0] a, b;
  reg         cin;

  wire [31:0] s_r, s_k, s_c;
  wire        c_r, c_k, c_c;

  adder_ripple u_ripple (.clk(clk), .a(a), .b(b), .cin(cin), .s(s_r), .cout(c_r),
    .a_q_o(), .b_q_o(), .cin_q_o());
  adder_ks     u_ks     (.clk(clk), .a(a), .b(b), .cin(cin), .s(s_k), .cout(c_k),
    .a_q_o(), .b_q_o(), .cin_q_o());
  adder_cla    u_cla    (.clk(clk), .a(a), .b(b), .cin(cin), .s(s_c), .cout(c_c),
    .a_q_o(), .b_q_o(), .cin_q_o());

  integer errors = 0;
  integer checks = 0;

  task automatic expect_all;
    input [31:0] ta, tb;
    input        tcin;
    reg   [32:0] exp;
    begin
      a = ta; b = tb; cin = tcin;
      @(posedge clk);      // operands captured into a_q/b_q/cin_q
      @(posedge clk);      // results captured
      #1;
      exp = {1'b0, ta} + {1'b0, tb} + {32'b0, tcin};
      checks = checks + 1;
      if ({c_r, s_r} !== exp) begin
        errors = errors + 1;
        if (errors < 6) $display("FAIL ripple a=%h b=%h cin=%b got=%h exp=%h", ta, tb, tcin, {c_r, s_r}, exp);
      end
      if ({c_k, s_k} !== exp) begin
        errors = errors + 1;
        if (errors < 6) $display("FAIL ks     a=%h b=%h cin=%b got=%h exp=%h", ta, tb, tcin, {c_k, s_k}, exp);
      end
      if ({c_c, s_c} !== exp) begin
        errors = errors + 1;
        if (errors < 6) $display("FAIL cla    a=%h b=%h cin=%b got=%h exp=%h", ta, tb, tcin, {c_c, s_c}, exp);
      end
    end
  endtask

  integer i;
  reg [31:0] ra, rb;

  initial begin
    errors = 0; checks = 0;
    a = 0; b = 0; cin = 0;

    // Directed: carry propagation, generation, kill, sign edges.
    expect_all(32'h0000_0000, 32'h0000_0000, 1'b0);
    expect_all(32'h0000_0000, 32'h0000_0000, 1'b1);
    expect_all(32'hFFFF_FFFF, 32'h0000_0001, 1'b0);   // full carry out
    expect_all(32'hFFFF_FFFF, 32'hFFFF_FFFF, 1'b0);   // all-propagate
    expect_all(32'hFFFF_FFFF, 32'hFFFF_FFFF, 1'b1);
    expect_all(32'h8000_0000, 32'h8000_0000, 1'b0);   // sign overflow
    expect_all(32'h7FFF_FFFF, 32'h0000_0001, 1'b0);
    expect_all(32'hAAAA_AAAA, 32'h5555_5555, 1'b0);   // alternating
    expect_all(32'hAAAA_AAAA, 32'h5555_5555, 1'b1);
    expect_all(32'h5555_5555, 32'hAAAA_AAAA, 1'b1);
    expect_all(32'h0000_FFFF, 32'hFFFF_0000, 1'b0);   // block boundaries
    expect_all(32'h0000_000F, 32'h0000_0001, 1'b0);
    expect_all(32'h1111_1111, 32'hEEEE_EEEE, 1'b0);
    expect_all(32'h0000_0001, 32'h0000_0000, 1'b1);
    expect_all(32'hFFFF_FFFE, 32'h0000_0001, 1'b1);
    expect_all(32'hDEAD_BEEF, 32'h1234_5678, 1'b0);
    expect_all(32'hDEAD_BEEF, 32'h1234_5678, 1'b1);

    // Random, both carry-ins.
    for (i = 0; i < 4000; i = i + 1) begin
      ra = $random;
      rb = $random;
      expect_all(ra, rb, i[0]);
      expect_all(rb, ra, ~i[0]);          // operand order must not matter
      expect_all(ra, ~ra, i[0]);          // all-propagate pattern
    end

    $display("ADDER-PROBE checks=%0d errors=%0d", checks, errors);
    if (errors == 0) $display("ADDER-PROBE: PASS");
    else             $display("ADDER-PROBE: FAIL");
    $finish;
  end

endmodule
