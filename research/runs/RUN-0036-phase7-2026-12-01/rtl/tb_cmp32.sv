// RUN-0036 — functional test for cmp32.
//
// Compares cmp32 against the exact behavioural definitions it replaces, over
// directed edge cases and 200,000 random operand pairs. Any mismatch is counted
// and printed; the test passes only with zero mismatches.
`timescale 1ns/1ps
module tb_cmp32;

  reg  [31:0] a, b;
  wire        eq, lt, lt_s;

  cmp32 dut (.a(a), .b(b), .eq(eq), .lt(lt), .lt_s(lt_s));

  wire exp_eq   = (a == b);
  wire exp_lt   = (a < b);
  wire exp_lt_s = ($signed(a) < $signed(b));

  integer errors = 0;
  integer checks = 0;

  task check;
    input [31:0] va, vb;
    begin
      a = va; b = vb; #1;
      checks = checks + 1;
      if (eq !== exp_eq || lt !== exp_lt || lt_s !== exp_lt_s) begin
        errors = errors + 1;
        if (errors <= 10)
          $display("MISMATCH a=%h b=%h got eq=%b lt=%b lt_s=%b exp eq=%b lt=%b lt_s=%b",
                   a, b, eq, lt, lt_s, exp_eq, exp_lt, exp_lt_s);
      end
    end
  endtask

  integer i;
  reg [31:0] ra, rb;

  initial begin
    // Directed: equality, +-1, sign boundary, extremes, carry/borrow edges.
    check(32'h0000_0000, 32'h0000_0000);
    check(32'hFFFF_FFFF, 32'hFFFF_FFFF);
    check(32'h0000_0000, 32'h0000_0001);
    check(32'h0000_0001, 32'h0000_0000);
    check(32'hFFFF_FFFF, 32'h0000_0000);
    check(32'h0000_0000, 32'hFFFF_FFFF);
    check(32'h7FFF_FFFF, 32'h8000_0000);
    check(32'h8000_0000, 32'h7FFF_FFFF);
    check(32'h8000_0000, 32'h8000_0000);
    check(32'h7FFF_FFFF, 32'h7FFF_FFFF);
    check(32'h0000_0000, 32'h8000_0000);
    check(32'h8000_0000, 32'h0000_0000);
    check(32'hFFFF_FFFE, 32'hFFFF_FFFF);
    check(32'hFFFF_FFFF, 32'hFFFF_FFFE);
    check(32'hDEAD_BEEF, 32'hDEAD_BEEF);
    check(32'h8000_0001, 32'h0000_0001);
    check(32'h0000_0001, 32'h8000_0001);
    check(32'h1234_5678, 32'h1234_5679);
    check(32'hFEDC_BA98, 32'hFEDC_BA97);

    for (i = 0; i < 200000; i = i + 1) begin
      ra = $random;
      rb = $random;
      check(ra, rb);
    end
    // Same operands differing only in one bit, to stress the prefix tree.
    for (i = 0; i < 640; i = i + 1) begin
      ra = $random;
      check(ra, ra ^ (32'd1 << (i % 32)));
      check(ra ^ (32'd1 << (i % 32)), ra);
    end

    $display("CMP32 checks=%0d errors=%0d", checks, errors);
    if (errors == 0) $display("CMP32 PASS");
    else             $display("CMP32 FAIL");
    $finish;
  end

endmodule