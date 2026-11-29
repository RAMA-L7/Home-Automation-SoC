//------------------------------------------------------------------------------
// RUN-0030 — directed ALU arithmetic bench (ADD/SUB/SLT/SLTU/branches/PC-rel).
//
// Purpose: prove that replacing the ALU adder does not change architectural
// behaviour, including the carry cases a ripple chain and a prefix tree handle
// differently (all-propagate, all-generate, signed overflow, block boundaries).
//
// Same harness as tb_isa.v: the core is driven through its real req/gnt/rvalid
// interface, results are observed in data memory. Every expected value is
// computed here from the operand pair, not from an assembler listing, so a
// shared bug in encoding and expectation is not possible for the checks that
// matter (the arithmetic itself).
//
//   iverilog -g2012 -o tb_alu_arith.vvp -s tb_alu_arith sim/.../tb_alu_arith.v \
//            <riscv_core file>
//------------------------------------------------------------------------------
`timescale 1ns/1ps

module tb_alu_arith;

  reg clk = 0;
  reg reset_n = 0;
  always #10 clk = ~clk;

  reg [31:0] imem [0:1023];
  reg [31:0] dmem [0:1023];

  wire        instr_req;
  wire [31:0] instr_addr, instr_rdata;
  wire        instr_rvalid, instr_err;
  reg         instr_gnt;

  wire        data_req, data_we;
  wire [31:0] data_addr, data_wdata, data_rdata;
  wire [3:0]  data_wstrb;
  wire        data_rvalid, data_err;
  reg         data_gnt;

  wire irq_irq, irq_timer, irq_soft;
  wire debug_halted, debug_running;

  riscv_core #(.RESET_PC(32'h0000_0000)) dut (
    .clk          (clk),
    .reset_n      (reset_n),
    .instr_req    (instr_req),
    .instr_addr   (instr_addr),
    .instr_gnt    (instr_gnt),
    .instr_rdata  (instr_rdata),
    .instr_rvalid (instr_rvalid),
    .instr_err    (instr_err),
    .data_req     (data_req),
    .data_we      (data_we),
    .data_addr    (data_addr),
    .data_wdata   (data_wdata),
    .data_wstrb   (data_wstrb),
    .data_gnt     (data_gnt),
    .data_rdata   (data_rdata),
    .data_rvalid  (data_rvalid),
    .data_err     (data_err),
    .irq_irq      (1'b0),
    .irq_timer    (1'b0),
    .irq_soft     (1'b0),
    .debug_req    (1'b0),
    .debug_halted (debug_halted),
    .debug_running(debug_running)
  );

  reg instr_pend = 0;
  reg [31:0] instr_rdata_q = 0;
  reg data_pend = 0;
  reg [31:0] data_rdata_q = 0;

  assign instr_gnt    = instr_req & ~instr_pend;
  assign instr_rvalid = instr_pend;
  assign instr_rdata  = instr_rdata_q;
  assign instr_err    = 1'b0;

  assign data_gnt    = data_req & ~data_pend;
  assign data_rvalid = data_pend;
  assign data_rdata  = data_rdata_q;
  assign data_err    = 1'b0;

  wire [9:0] di = data_addr[11:2];

  always @(posedge clk) begin
    if (!reset_n) instr_pend <= 0;
    else begin
      if (instr_gnt) begin
        instr_rdata_q <= imem[instr_addr[11:2]];
        instr_pend    <= 1;
      end else if (instr_pend) instr_pend <= 0;
    end
  end

  always @(posedge clk) begin
    if (!reset_n) data_pend <= 0;
    else begin
      if (data_gnt) begin
        if (data_we) begin
          if (data_wstrb[0]) dmem[di][7:0]   <= data_wdata[7:0];
          if (data_wstrb[1]) dmem[di][15:8]  <= data_wdata[15:8];
          if (data_wstrb[2]) dmem[di][23:16] <= data_wdata[23:16];
          if (data_wstrb[3]) dmem[di][31:24] <= data_wdata[31:24];
        end else data_rdata_q <= dmem[di];
        data_pend <= 1;
      end else if (data_pend) data_pend <= 0;
    end
  end

  //--------------------------------------------------------------------------
  // Encoders
  //--------------------------------------------------------------------------
  localparam [6:0] OP_REG = 7'b0110011, OP_IMM = 7'b0010011, OP_LUI = 7'b0110111,
                   OP_AUIPC = 7'b0010111, OP_JAL = 7'b1101111, OP_JALR = 7'b1100111,
                   OP_BR = 7'b1100011, OP_STORE = 7'b0100011;

  function [31:0] enc_r(input [6:0] f7, input [4:0] rs2, input [4:0] rs1,
                        input [2:0] f3, input [4:0] rd, input [6:0] op);
    enc_r = {f7, rs2, rs1, f3, rd, op};
  endfunction

  function [31:0] enc_i(input [11:0] imm, input [4:0] rs1, input [2:0] f3,
                        input [4:0] rd, input [6:0] op);
    enc_i = {imm, rs1, f3, rd, op};
  endfunction

  function [31:0] enc_s(input [11:0] imm, input [4:0] rs2, input [4:0] rs1,
                        input [2:0] f3);
    enc_s = {imm[11:5], rs2, rs1, f3, imm[4:0], OP_STORE};
  endfunction

  function [31:0] enc_u(input [19:0] imm20, input [4:0] rd, input [6:0] op);
    enc_u = {imm20, rd, op};
  endfunction

  function [31:0] enc_b(input [12:0] off, input [4:0] rs2, input [4:0] rs1,
                        input [2:0] f3);
    enc_b = {off[12], off[10:5], rs2, rs1, f3, off[4:1], off[11], OP_BR};
  endfunction

  function [31:0] enc_j(input [20:0] off, input [4:0] rd);
    enc_j = {off[20], off[10:1], off[11], off[19:12], rd, OP_JAL};
  endfunction

  integer pc = 0;

  task emit(input [31:0] w);
    begin
      imem[pc >> 2] = w;
      pc = pc + 4;
    end
  endtask

  // li rd, v  ==  lui rd, hi ; addi rd, rd, lo
  task li(input [4:0] rd, input [31:0] v);
    reg [19:0] hi;
    begin
      hi = v[31:12] + {19'b0, v[11]};
      emit(enc_u(hi, rd, OP_LUI));
      emit(enc_i(v[11:0], rd, 3'b000, rd, OP_IMM));
    end
  endtask

  task sw_abs(input [4:0] rs, input [11:0] addr);
    begin
      emit(enc_s(addr, rs, 5'd0, 3'b010));
    end
  endtask

  //--------------------------------------------------------------------------
  // Program
  //--------------------------------------------------------------------------
  reg [31:0] A [0:11];
  reg [31:0] B [0:11];
  integer i;
  integer base;
  integer auipc_pc, jal_pc;

  initial begin
    for (int k = 0; k < 1024; k = k + 1) begin
      imem[k] = 32'h00000013;   // nop
      dmem[k] = 32'h0;
    end
    pc = 0;

    // Carry-pattern operand pairs.
    A[0] = 32'h0000_0000; B[0] = 32'h0000_0000;
    A[1] = 32'h0000_0001; B[1] = 32'hFFFF_FFFF;
    A[2] = 32'hFFFF_FFFF; B[2] = 32'h0000_0001;
    A[3] = 32'hFFFF_FFFF; B[3] = 32'hFFFF_FFFF;
    A[4] = 32'h7FFF_FFFF; B[4] = 32'h0000_0001;
    A[5] = 32'h8000_0000; B[5] = 32'h8000_0000;
    A[6] = 32'hAAAA_AAAA; B[6] = 32'h5555_5555;
    A[7] = 32'h0000_FFFF; B[7] = 32'h0000_0001;
    A[8] = 32'h0000_000F; B[8] = 32'h0000_0001;
    A[9] = 32'hDEAD_BEEF; B[9] = 32'h1234_5678;
    A[10] = 32'hFFFF_FFFE; B[10] = 32'h0000_0001;
    A[11] = 32'h1111_1111; B[11] = 32'hEEEE_EEEE;

    for (i = 0; i < 12; i = i + 1) begin
      base = i * 16;
      li(5'd1, A[i]);
      li(5'd2, B[i]);
      emit(enc_r(7'b0000000, 5'd2, 5'd1, 3'b000, 5'd5, OP_REG));  // add
      emit(enc_r(7'b0100000, 5'd2, 5'd1, 3'b000, 5'd6, OP_REG));  // sub
      emit(enc_r(7'b0000000, 5'd2, 5'd1, 3'b010, 5'd7, OP_REG));  // slt
      emit(enc_r(7'b0000000, 5'd2, 5'd1, 3'b011, 5'd8, OP_REG));  // sltu
      sw_abs(5'd5, base + 0);
      sw_abs(5'd6, base + 4);
      sw_abs(5'd7, base + 8);
      sw_abs(5'd8, base + 12);
    end

    // Branch taken when signed -2 < 1: x9 = 1 if taken, 7 if not.
    //   addi x9,7 ; blt +8 ; jal +8 ; addi x9,1 ; sw
    li(5'd1, 32'hFFFF_FFFE);
    li(5'd2, 32'h0000_0001);
    emit(enc_i(12'd7, 5'd0, 3'b000, 5'd9, OP_IMM));
    emit(enc_b(13'd8, 5'd2, 5'd1, 3'b100));
    emit(enc_j(21'd8, 5'd0));
    emit(enc_i(12'd1, 5'd0, 3'b000, 5'd9, OP_IMM));
    sw_abs(5'd9, 12'h0C0);

    // bgeu taken when 0xFFFFFFFF >=u 1 (signed it would be < 1).
    li(5'd1, 32'hFFFF_FFFF);
    li(5'd2, 32'h0000_0001);
    emit(enc_i(12'd7, 5'd0, 3'b000, 5'd9, OP_IMM));
    emit(enc_b(13'd8, 5'd2, 5'd1, 3'b111));
    emit(enc_j(21'd8, 5'd0));
    emit(enc_i(12'd1, 5'd0, 3'b000, 5'd9, OP_IMM));
    sw_abs(5'd9, 12'h0C4);

    // PC-relative: auipc x10,0 -> its own address; jal x11,+8 -> link = pc+4.
    auipc_pc = pc;
    emit(enc_u(20'h00000, 5'd10, OP_AUIPC));
    sw_abs(5'd10, 12'h0C8);
    jal_pc = pc;
    emit(enc_j(21'd8, 5'd11));
    emit(enc_i(12'd0, 5'd0, 3'b000, 5'd11, OP_IMM));   // skipped by the jal
    sw_abs(5'd11, 12'h0CC);

    // Halt: jal x0, 0 -> branch to itself.
    emit(enc_j(21'd0, 5'd0));
  end

  //--------------------------------------------------------------------------
  // Checking
  //--------------------------------------------------------------------------
  integer errors = 0;
  integer checks = 0;
  reg [31:0] exp_add, exp_sub;
  reg        exp_slt, exp_sltu;

  task chk(input [11:0] addr, input [31:0] exp, input [8*48-1:0] name);
    begin
      checks = checks + 1;
      if (dmem[addr >> 2] !== exp) begin
        errors = errors + 1;
        $display("[alu] FAIL %0s: mem[0x%03h] = 0x%08h expected 0x%08h",
                 name, addr, dmem[addr >> 2], exp);
      end
    end
  endtask

  initial begin
    $display("=== RUN-0030 directed ALU arithmetic test ===");
    repeat (10) @(posedge clk);
    reset_n = 1;
    repeat (12000) @(posedge clk);

    for (i = 0; i < 12; i = i + 1) begin
      base = i * 16;
      exp_add  = A[i] + B[i];
      exp_sub  = A[i] - B[i];
      exp_slt  = ($signed(A[i]) < $signed(B[i]));
      exp_sltu = (A[i] < B[i]);
      chk(base + 0,  exp_add,  "add");
      chk(base + 4,  exp_sub,  "sub");
      chk(base + 8,  {31'b0, exp_slt},  "slt");
      chk(base + 12, {31'b0, exp_sltu}, "sltu");
    end

    chk(12'h0C0, 32'h0000_0001, "blt  -2 < 1 taken");
    chk(12'h0C4, 32'h0000_0001, "bgeu 0xFFFFFFFF >=u 1 taken");
    chk(12'h0C8, auipc_pc,      "auipc pc-relative value");
    chk(12'h0CC, jal_pc + 4,    "jal link value");

    $display("[alu] checks: %0d, failures: %0d", checks, errors);
    if (errors != 0) begin
      $display("[alu] RESULT: FAIL");
      $fatal(1, "[alu] %0d check(s) failed", errors);
    end
    $display("[alu] RESULT: PASS");
    $finish;
  end

  initial begin
    #2_000_000;
    $display("[alu] TIMEOUT");
    $fatal(1, "[alu] simulation timeout");
  end

endmodule
