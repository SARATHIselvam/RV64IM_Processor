`timescale 1ns/1ps

module tb_rv64im_verification;

    localparam integer MAX_INSTRUCTIONS = 512;
    localparam integer WATCHDOG_CYCLES  = 12000;

    // What must happen to each instruction
    localparam integer K_NOWB = 0;   // retires once, writes no register
    localparam integer K_WB   = 1;   // retires once, writes rd with a known value
    localparam integer K_SKIP = 2;   // wrong path: must never retire
    localparam integer K_TRAP = 3;   // must trap, never retire

    localparam integer K_MANY = 4;   // handler code: may retire any number of times
    localparam integer K_IRET = 5;   // instret read: value = instructions retired before it
    localparam logic [63:0] FAR = 64'h20000;   // outside IMEM and DMEM
    localparam logic [31:0] NOP = 32'h00000013, MRET = 32'h30200073;

    localparam logic [6:0] OP_IMM = 7'b0010011, OP_IMM32 = 7'b0011011,
                           OP = 7'b0110011, OP32 = 7'b0111011, LOAD = 7'b0000011;

    logic clk = 1'b0;
    logic rst = 1'b1;
    logic tm_irq = 1'b0;
    integer irq_taken = 0, irq_at = -1, exp_traps = 0, b2b = 0, exlog = 0;
    integer dmem_errors = 0, fwd_exmem = 0, fwd_memwb = 0, opstall = 0;
    always #5 clk = ~clk;

    logic        imem_req_valid, imem_req_ready, imem_req_fire;
    logic        imem_rsp_valid, imem_rsp_ready, imem_rsp_error;
    logic        dmem_req_valid, dmem_req_ready, dmem_req_fire, dmem_req_write;
    logic        dmem_rsp_valid, dmem_rsp_error;
    logic [63:0] imem_req_addr, imem_rsp_data, dmem_req_addr, dmem_req_wdata, dmem_rsp_rdata;
    logic [7:0]  dmem_req_strb;

    // Empty init files: the testbench loads the memories itself
    rv64im_soc #(.IMEM_INIT_FILE(""), .DMEM_INIT_FILE("")) dut (
        .clk(clk), .rst(rst),
        .software_irq_pending(1'b0), .timer_irq_pending(tm_irq), .external_irq_pending(1'b0),
        .mon_imem_req_valid(imem_req_valid), .mon_imem_req_ready(imem_req_ready),
        .mon_imem_req_addr(imem_req_addr),   .mon_imem_req_fire(imem_req_fire),
        .mon_imem_rsp_valid(imem_rsp_valid), .mon_imem_rsp_ready(imem_rsp_ready),
        .mon_imem_rsp_data(imem_rsp_data),   .mon_imem_rsp_error(imem_rsp_error),
        .mon_dmem_req_valid(dmem_req_valid), .mon_dmem_req_ready(dmem_req_ready),
        .mon_dmem_req_fire(dmem_req_fire),   .mon_dmem_req_addr(dmem_req_addr),
        .mon_dmem_req_write(dmem_req_write), .mon_dmem_req_wdata(dmem_req_wdata),
        .mon_dmem_req_strb(dmem_req_strb),   .mon_dmem_rsp_valid(dmem_rsp_valid),
        .mon_dmem_rsp_rdata(dmem_rsp_rdata), .mon_dmem_rsp_error(dmem_rsp_error));

    logic [31:0] image     [0:MAX_INSTRUCTIONS-1];
    logic [63:0] exp_value [0:MAX_INSTRUCTIONS-1];
    integer      kind      [0:MAX_INSTRUCTIONS-1];
    integer      phase_of  [0:MAX_INSTRUCTIONS-1];
    integer      seen      [0:MAX_INSTRUCTIONS-1];

    integer count = 0, phase = 0, marker_index = 0;
    integer pass_count = 0, fail_count = 0;
    integer cycles = 0, retired = 0, traps = 0;
    integer dmem_reqs = 0, dmem_rsps = 0, stability_errors = 0, bus_errors = 0;
    integer md_cycles = 0, loaduse_cycles = 0, csr_cycles = 0, redirects = 0;
    logic   completed = 1'b0;

    // ============================================================
    // ENCODERS
    // ============================================================
    function automatic logic [31:0] enc_i(input integer imm, rs1, f3, rd, input logic [6:0] opc);
        enc_i = {imm[11:0], rs1[4:0], f3[2:0], rd[4:0], opc};
    endfunction
    function automatic logic [31:0] enc_r(input integer f7, rs2, rs1, f3, rd, input logic [6:0] opc);
        enc_r = {f7[6:0], rs2[4:0], rs1[4:0], f3[2:0], rd[4:0], opc};
    endfunction
    function automatic logic [31:0] enc_s(input integer imm, rs2, rs1, f3);
        enc_s = {imm[11:5], rs2[4:0], rs1[4:0], f3[2:0], imm[4:0], 7'b0100011};
    endfunction
    function automatic logic [31:0] enc_b(input integer imm, rs2, rs1, f3);
        enc_b = {imm[12], imm[10:5], rs2[4:0], rs1[4:0], f3[2:0], imm[4:1], imm[11], 7'b1100011};
    endfunction
    function automatic logic [31:0] enc_u(input integer imm20, rd, input logic [6:0] opc);
        enc_u = {imm20[19:0], rd[4:0], opc};
    endfunction
    function automatic logic [31:0] enc_j(input integer imm, rd);
        enc_j = {imm[20], imm[10:1], imm[11], imm[19:12], rd[4:0], 7'b1101111};
    endfunction
    function automatic logic [31:0] enc_csr(input logic [11:0] a, input integer rs1, f3, rd);
        enc_csr = {a, rs1[4:0], f3[2:0], rd[4:0], 7'b1110011};
    endfunction

    // ============================================================
    // EMITTERS
    // ============================================================
    task automatic emit(input logic [31:0] inst, input integer k, input logic [63:0] value);
        if (count >= MAX_INSTRUCTIONS) $fatal(1, "[FATAL] Instruction image overflow");
        image[count] = inst; kind[count] = k; exp_value[count] = value;
        phase_of[count] = phase; seen[count] = 0; count = count + 1;
    endtask
    task automatic wb  (input logic [31:0] inst, input logic [63:0] v); emit(inst, K_WB, v);    endtask
    task automatic nowb(input logic [31:0] inst);                       emit(inst, K_NOWB, 0);  endtask
    task automatic skip(input logic [31:0] inst);                       emit(inst, K_SKIP, 0);  endtask

    // A taken branch must skip the next instruction; a not-taken one must run it
    task automatic br(input integer f3, rs1, rs2, input logic taken);
        nowb(enc_b(8, rs2, rs1, f3));
        if (taken) skip(enc_i(99, 0, 0, 18, OP_IMM));
        else       wb  (enc_i(7,  0, 0, 19, OP_IMM), 7);
    endtask

    // ============================================================
    // PROGRAM
    // ============================================================
    task automatic build_program;
        integer handler_index, mepc_index, ecall_index;

        phase = 1;  // ALU
        wb(enc_i(12, 0, 0, 1, OP_IMM), 12);
        wb(enc_i(3,  0, 0, 2, OP_IMM), 3);
        wb(enc_r(0,    2, 1, 0, 3, OP), 15);                       // ADD
        wb(enc_r('h20, 2, 1, 0, 4, OP), 9);                        // SUB
        wb(enc_i(1, 1, 1, 5, OP_IMM), 24);                         // SLLI
        wb(enc_i(3, 5, 5, 6, OP_IMM), 3);                          // SRLI
        nowb(enc_i(5, 1, 0, 0, OP_IMM));                           // write to x0
        wb(enc_r(0, 2, 1, 7, 3, OP), 0);                           // AND
        wb(enc_r(0, 2, 1, 6, 3, OP), 15);                          // OR
        wb(enc_r(0, 2, 1, 4, 3, OP), 15);                          // XOR
        wb(enc_r(0, 2, 1, 1, 3, OP), 96);                          // SLL
        wb(enc_i(-16, 0, 0, 7, OP_IMM), -64'sd16);
        wb(enc_r(0,    2, 7, 5, 3, OP), 64'h1FFF_FFFF_FFFF_FFFE);  // SRL
        wb(enc_r('h20, 2, 7, 5, 3, OP), -64'sd2);                  // SRA
        wb(enc_r(0, 2, 7, 2, 3, OP), 1);                           // SLT
        wb(enc_r(0, 2, 7, 3, 3, OP), 0);                           // SLTU
        wb(enc_i(0,  7, 2, 3, OP_IMM), 1);                         // SLTI
        wb(enc_i(-1, 1, 3, 3, OP_IMM), 1);                         // SLTIU
        wb(enc_i(10, 1, 7, 3, OP_IMM), 8);                         // ANDI
        wb(enc_i(3,  1, 6, 3, OP_IMM), 15);                        // ORI
        wb(enc_i(-1, 1, 4, 3, OP_IMM), -64'sd13);                  // XORI
        wb(enc_i('h402, 7, 5, 3, OP_IMM), -64'sd4);                // SRAI
        wb(enc_u(1, 9, 7'b0010111), 64'(count*4) + 64'h1000);      // AUIPC

        phase = 2;  // RV64 word operations
        wb(enc_u('h80000, 7, 7'b0110111), 64'hFFFF_FFFF_8000_0000);
        wb(enc_i(-1, 7, 0, 8, OP_IMM32), 64'h0000_0000_7FFF_FFFF); // ADDIW
        wb(enc_i(1,  8, 0, 9, OP_IMM32), 64'hFFFF_FFFF_8000_0000); // ADDIW overflow
        wb(enc_r(0,    8, 8, 0, 3, OP32), -64'sd2);                // ADDW
        wb(enc_r('h20, 1, 2, 0, 3, OP32), -64'sd9);                // SUBW
        wb(enc_i(28,   1, 1, 3, OP_IMM32), 64'hFFFF_FFFF_C000_0000); // SLLIW
        wb(enc_i(4,    7, 5, 3, OP_IMM32), 64'h0000_0000_0800_0000); // SRLIW
        wb(enc_i('h404,7, 5, 3, OP_IMM32), 64'hFFFF_FFFF_F800_0000); // SRAIW
        wb(enc_r(0,    2, 1, 1, 3, OP32), 96);                       // SLLW
        wb(enc_r(0,    2, 7, 5, 3, OP32), 64'h0000_0000_1000_0000);  // SRLW
        wb(enc_r('h20, 2, 7, 5, 3, OP32), 64'hFFFF_FFFF_F000_0000);  // SRAW

        phase = 3;  // RV64M
        wb(enc_r(1, 2, 1, 0, 3, OP), 36);                          // MUL
        wb(enc_r(1, 2, 1, 4, 3, OP), 4);                           // DIV
        wb(enc_r(1, 2, 1, 6, 3, OP), 0);                           // REM
        wb(enc_i(-2, 0, 0, 29, OP_IMM), -64'sd2);
        wb(enc_i(3,  0, 0, 30, OP_IMM), 3);
        wb(enc_r(1, 30, 29, 1, 3, OP), -64'sd1);                   // MULH
        wb(enc_r(1, 30, 29, 2, 3, OP), -64'sd1);                   // MULHSU
        wb(enc_r(1, 30, 29, 3, 3, OP), 2);                         // MULHU
        wb(enc_r(1, 30, 29, 4, 3, OP), 0);                         // DIV  -2/3
        wb(enc_r(1, 30, 29, 6, 3, OP), -64'sd2);                   // REM  -2%3
        wb(enc_r(1, 2, 8, 0, 3, OP32), 64'h0000_0000_7FFF_FFFD);   // MULW
        wb(enc_r(1, 2, 7, 4, 3, OP32), 64'hFFFF_FFFF_D555_5556);   // DIVW
        wb(enc_r(1, 2, 7, 5, 3, OP32), 64'h0000_0000_2AAA_AAAA);   // DIVUW
        wb(enc_r(1, 2, 7, 6, 3, OP32), -64'sd2);                   // REMW
        wb(enc_r(1, 2, 7, 7, 3, OP32), 2);                         // REMUW
        wb(enc_i(0, 0, 0, 20, OP_IMM), 0);
        wb(enc_r(1, 20, 1, 4, 3, OP), '1);                         // DIV by zero
        wb(enc_r(1, 20, 1, 5, 3, OP), '1);                         // DIVU by zero
        wb(enc_r(1, 20, 1, 6, 3, OP), 12);                         // REM by zero
        wb(enc_r(1, 20, 1, 7, 3, OP), 12);                         // REMU by zero
        wb(enc_u('h80000, 26, 7'b0110111), 64'hFFFF_FFFF_8000_0000);
        wb(enc_i(32, 26, 1, 26, OP_IMM), 64'h8000_0000_0000_0000);
        wb(enc_i(-1, 0, 0, 27, OP_IMM), '1);
        wb(enc_r(1, 27, 26, 4, 3, OP), 64'h8000_0000_0000_0000);   // overflow
        wb(enc_r(1, 27, 26, 6, 3, OP), 0);

        phase = 4;  // loads and stores
        wb(enc_u(8, 10, 7'b0110111), 64'h8000);
        wb(enc_i(127, 0, 0, 11, OP_IMM), 127);
        nowb(enc_s(0, 11, 10, 0));                                 // SB
        wb(enc_i(0, 10, 4, 12, LOAD), 127);                        // LBU
        wb(enc_i(0, 10, 0, 13, LOAD), 127);                        // LB
        wb(enc_i(-1, 0, 0, 14, OP_IMM), '1);
        nowb(enc_s(8, 14, 10, 3));                                 // SD
        wb(enc_i(8, 10, 3, 15, LOAD), '1);                         // LD
        wb(enc_i(8, 10, 0, 15, LOAD), '1);                         // LB sign
        wb(enc_i(8, 10, 4, 15, LOAD), 255);                        // LBU zero
        nowb(enc_s(16, 14, 10, 1));                                // SH
        wb(enc_i(16, 10, 1, 15, LOAD), '1);                        // LH
        wb(enc_i(16, 10, 5, 15, LOAD), 64'hFFFF);                  // LHU
        nowb(enc_s(20, 7, 10, 2));                                 // SW
        wb(enc_i(20, 10, 2, 15, LOAD), 64'hFFFF_FFFF_8000_0000);   // LW
        wb(enc_i(20, 10, 6, 15, LOAD), 64'h0000_0000_8000_0000);   // LWU
        wb(enc_i(8, 10, 3, 29, LOAD), '1);                         // load-use
        wb(enc_r(0, 29, 1, 0, 30, OP), 11);

        phase = 5;  // branches: x16 = -1, x17 = 1
        wb(enc_i(-1, 0, 0, 16, OP_IMM), '1);
        wb(enc_i(1,  0, 0, 17, OP_IMM), 1);
        br(0, 17, 17, 1); br(0, 16, 17, 0);                        // BEQ
        br(1, 16, 17, 1); br(1, 17, 17, 0);                        // BNE
        br(4, 16, 17, 1); br(4, 17, 16, 0);                        // BLT
        br(5, 17, 16, 1); br(5, 16, 17, 0);                        // BGE
        br(6, 17, 16, 1); br(6, 16, 17, 0);                        // BLTU
        br(7, 16, 17, 1); br(7, 17, 16, 0);                        // BGEU

        phase = 6;  // jumps
        wb(enc_j(8, 5), 64'(count*4) + 4);                         // JAL
        skip(enc_i(99, 0, 0, 18, OP_IMM));
        wb(enc_u(0, 6, 7'b0010111), 64'(count*4));                 // AUIPC
        wb(enc_i(12, 6, 0, 7, 7'b1100111), 64'(count*4) + 4);      // JALR
        skip(enc_i(99, 0, 0, 18, OP_IMM));

        phase = 7;  // Zicsr: every old value is read back and checked
        wb(enc_csr(12'h340, 1, 1, 5), 0);                          // CSRRW  -> 12
        wb(enc_csr(12'h340, 2, 2, 5), 12);                         // CSRRS  -> 15
        wb(enc_csr(12'h340, 1, 3, 5), 15);                         // CSRRC  -> 3
        wb(enc_csr(12'h340, 5, 5, 5), 3);                          // CSRRWI -> 5
        wb(enc_csr(12'h340, 2, 6, 5), 5);                          // CSRRSI -> 7
        wb(enc_csr(12'h340, 1, 7, 5), 7);                          // CSRRCI -> 6
        wb(enc_csr(12'h340, 0, 2, 5), 6);

        phase = 8;  // ECALL -> handler -> MRET
        nowb(enc_j(36, 0));                                        // jump over handler
        handler_index = count;
        mepc_index = count;
        wb(enc_csr(12'h341, 0, 2, 20), 0);                         // value patched below
        wb(enc_csr(12'h342, 0, 2, 21), 11);                        // mcause
        wb(enc_i(4, 20, 0, 20, OP_IMM), 0);                        // value patched below
        nowb(enc_csr(12'h341, 20, 1, 0));                          // mepc = mepc + 4
        nowb(32'h00000013);
        nowb(32'h00000013);
        nowb(32'h00000013);
        nowb(32'h30200073);                                        // MRET
        wb(enc_i(handler_index*4, 0, 0, 22, OP_IMM), 64'(handler_index*4));
        nowb(enc_csr(12'h305, 22, 1, 0));                          // mtvec
        ecall_index = count;
        emit(32'h00000073, K_TRAP, 0);                             // ECALL
        exp_value[mepc_index]     = 64'(ecall_index*4);
        exp_value[mepc_index + 2] = 64'(ecall_index*4) + 4;
        wb(enc_i(77, 0, 0, 23, OP_IMM), 77);                       // runs only if MRET works

        build_extra();

        phase = 9;  // completion
        marker_index = count;
        wb(enc_i('h5A5, 0, 0, 31, OP_IMM), 64'h5A5);
        nowb(32'h0000006F);
    endtask

    // A trapping instruction: exp_value holds the expected mcause
    task automatic trp(input logic [31:0] inst, input integer cause);
        emit(inst, K_TRAP, 64'(cause)); exp_traps = exp_traps + 1;
    endtask
    task automatic many(input logic [31:0] inst); emit(inst, K_MANY, 0); endtask

    task automatic build_extra;
        integer h, alt, over, stale, target, i;

        phase = 10;  // back-to-back forwarding, load-use, CSR interlock
        wb(enc_i(1, 0, 0, 5, OP_IMM), 1);
        wb(enc_r(0, 5, 5, 0, 5, OP), 2);                           // needs EX/MEM
        wb(enc_r(0, 5, 5, 0, 5, OP), 4);
        nowb(enc_s(32, 1, 10, 3));                                 // mem[32] = 12
        wb(enc_i(32, 10, 3, 6, LOAD), 12);
        wb(enc_r(0, 6, 6, 0, 7, OP), 24);                          // load-use
        wb(enc_i(32, 10, 3, 8, LOAD), 12);
        nowb(enc_s(40, 8, 10, 3));                                 // load -> store data
        wb(enc_i(40, 10, 3, 9, LOAD), 12);
        br(0, 9, 1, 1);                                            // load -> branch
        nowb(enc_csr(12'h340, 1, 1, 0));
        wb(enc_csr(12'h340, 0, 2, 7), 12);                         // CSR interlock
        nowb(enc_csr(12'h340, 6, 5, 0));                           // restore mscratch = 6

        phase = 11;  // older result needed while a load/store blocks the pipe
        wb(enc_i(0, 0, 0, 5, OP_IMM), 0);
        wb(enc_r(1, 2, 1, 4, 5, OP), 4);                           // DIV
        wb(enc_i(32, 10, 3, 6, LOAD), 12);
        wb(enc_r(0, 0, 5, 0, 7, OP), 4);                           // rs1
        wb(enc_i(0, 0, 0, 5, OP_IMM), 0);
        wb(enc_r(1, 2, 1, 0, 5, OP), 36);                          // MUL
        nowb(enc_s(48, 1, 10, 3));
        wb(enc_r(0, 5, 0, 0, 7, OP), 36);                          // rs2

        phase = 12;  // fence
        nowb(32'h0FF0000F);
        nowb(32'h0000100F);

        phase = 13;  // exceptions, with their own handler
        over = count;
        nowb(NOP);                                                 // patched: jump over handlers
        h = count;
        many(enc_csr(12'h341, 0, 2, 20));                          // x20 = mepc
        many(enc_csr(12'h342, 0, 2, 21));                          // x21 = mcause
        many(enc_i(1, 0, 0, 22, OP_IMM));
        many(enc_b(12, 22, 21, 1));                                // cause != 1
        many(enc_i(0, 1, 0, 20, OP_IMM));                          // fetch fault: return to ra
        many(enc_j(8, 0));
        many(enc_i(4, 20, 0, 20, OP_IMM));                         // else mepc + 4
        many(enc_csr(12'h341, 20, 1, 0));
        many(NOP); many(NOP); many(NOP);
        many(MRET);
        alt = count;
        skip(enc_j((h - count)*4, 0));                             // only reached by a stale mtvec
        image[over] = enc_j((count - over)*4, 0);

        wb(enc_i(h*4, 0, 0, 24, OP_IMM), 64'(h*4));
        nowb(enc_csr(12'h305, 24, 1, 0));
        wb(enc_u('h20, 25, 7'b0110111), FAR);
        wb(enc_i(55, 0, 0, 5, OP_IMM), 55);
        trp(32'h00100073, 3);                                      // EBREAK
        trp(32'h00000000, 2);                                      // illegal
        trp(32'hFFFFFFFF, 2);
        trp(enc_csr(12'h7C0, 0, 2, 5), 2);                         // unknown CSR
        trp(enc_i(2, 10, 2, 5, LOAD), 4);                          // misaligned load
        trp(enc_s(2, 1, 10, 2), 6);                                // misaligned store
        trp(enc_i(0, 25, 3, 5, LOAD), 5);                          // load access fault
        trp(enc_s(0, 1, 25, 3), 7);                                // store access fault
        trp(enc_i(2, 0, 0, 0, 7'b1100111), 0);                     // misaligned jump
        wb(enc_i(0, 5, 0, 6, OP_IMM), 55);                         // x5 must be untouched
        wb(enc_i(0, 25, 0, 1, 7'b1100111), 64'(count*4) + 4);      // jalr x1, 0(x25)
        exp_traps = exp_traps + 1;                                 // fetch access fault

        phase = 14;  // MRET immediately after writing mepc
        stale = count + 8; target = count + 9;
        wb(enc_i(stale*4, 0, 0, 24, OP_IMM), 64'(stale*4));
        nowb(enc_csr(12'h341, 24, 1, 0));
        nowb(NOP); nowb(NOP); nowb(NOP);
        wb(enc_i(target*4, 0, 0, 24, OP_IMM), 64'(target*4));
        nowb(enc_csr(12'h341, 24, 1, 0));
        nowb(MRET);
        skip(NOP);                                                 // old mepc points here
        nowb(NOP);

        phase = 15;  // trap immediately after writing mtvec
        wb(enc_i(alt*4, 0, 0, 24, OP_IMM), 64'(alt*4));
        nowb(enc_csr(12'h305, 24, 1, 0));
        nowb(NOP); nowb(NOP); nowb(NOP);
        wb(enc_i(h*4, 0, 0, 24, OP_IMM), 64'(h*4));
        nowb(enc_csr(12'h305, 24, 1, 0));
        trp(32'h00000073, 11);

        phase = 16;  // instret must count every older instruction
        nowb(NOP); nowb(NOP);
        emit(enc_csr(12'hC02, 0, 2, 7), K_IRET, 0);

        phase = 17;  // timer interrupt probe (reported, not failed)
        wb(enc_i('h80, 0, 0, 24, OP_IMM), 'h80);
        nowb(enc_csr(12'h304, 24, 1, 0));
        irq_at = count;
        nowb(enc_csr(12'h300, 8, 6, 0));                           // MIE = 1
        for (i = 0; i < 6; i = i + 1) many(NOP);
        nowb(enc_csr(12'h300, 8, 7, 0));                           // MIE = 0
    endtask

    // ============================================================
    // BACK-TO-BACK MODE (+B2B): feed one instruction per cycle
    // straight into the core, bypassing the slow fetch unit
    // ============================================================
    logic [63:0] bpc = 0;
    logic        b_valid = 0, b_fault = 0;
    logic [31:0] b_inst = 0;
    // re-applied every cycle, half a cycle before the clock edge that uses it
    always @(negedge clk) if (b2b != 0) begin
        #1;
        b_valid = !rst && dut.u_rv64im_core.pc_redirect_valid !== 1'b1;
        b_fault = b_valid && bpc >= 64'h8000;
        b_inst  = bpc >= 64'h8000 ? 32'd0 : ((bpc >> 2) < count ? image[bpc[10:2]] : NOP);
        force dut.u_rv64im_core.fetch_valid = b_valid;
        force dut.u_rv64im_core.fetch_pc    = bpc;
        force dut.u_rv64im_core.fetch_inst  = b_inst;
        force dut.u_rv64im_core.fetch_fault = b_fault;
    end
    always @(posedge clk) begin
        if (rst) bpc <= 0;
        else if (dut.u_rv64im_core.pc_redirect_valid)
            bpc <= dut.u_rv64im_core.trap_accept   ? dut.u_rv64im_core.trap_target :
                   dut.u_rv64im_core.mret_redirect ? dut.u_rv64im_core.mret_target :
                                                     dut.u_rv64im_core.ex_redirect_target;
        else if (b_valid && dut.u_rv64im_core.if_id_enable) bpc <= bpc + 4;
    end
    initial begin
        exlog = $test$plusargs("EXLOG");
        if ($test$plusargs("VCD")) begin $dumpfile("rv64im_debug.vcd"); $dumpvars(0, tb_rv64im_verification); end

    end

    // ============================================================
    // CHECK HELPERS
    // ============================================================
    task automatic check(input logic condition, input string what);
        if (condition === 1'b1) pass_count = pass_count + 1;
        else begin
            fail_count = fail_count + 1;
            $display("[FAIL] %s", what);
        end
    endtask

    // ============================================================
    // MONITORS
    // One block, sampled at negedge where all signals are settled
    // ============================================================
    logic        i_stall = 0, d_stall = 0, d_write;
    logic [63:0] i_addr, d_addr, d_data;
    logic [7:0]  d_strb;

    always @(negedge clk) begin : MONITOR
        integer idx;
        logic [31:0] inst;
        if (!rst && !completed) begin
            cycles = cycles + 1;

            // retirement: every instruction is checked as it completes
            if (dut.u_rv64im_core.retire_valid === 1'b1) begin
                retired = retired + 1;
                idx = dut.u_rv64im_core.mem_wb_q.pc >> 2;
                if (idx < 0 || idx >= count)
                    check(1'b0, $sformatf("retired PC %h is outside the program", dut.u_rv64im_core.mem_wb_q.pc));
                else begin
                    inst = image[idx];
                    seen[idx] = seen[idx] + 1;
                    check(kind[idx] != K_SKIP && kind[idx] != K_TRAP,
                          $sformatf("phase %0d PC %h inst %h retired but should not", phase_of[idx], idx*4, inst));
                    if (kind[idx] == K_WB)
                        check(dut.u_rv64im_core.rf_we === 1'b1 &&
                              dut.u_rv64im_core.rf_waddr === inst[11:7] &&
                              dut.u_rv64im_core.rf_wdata === exp_value[idx],
                              $sformatf("phase %0d PC %h inst %h: x%0d expected %h, got we=%b x%0d=%h",
                                        phase_of[idx], idx*4, inst, inst[11:7], exp_value[idx],
                                        dut.u_rv64im_core.rf_we, dut.u_rv64im_core.rf_waddr,
                                        dut.u_rv64im_core.rf_wdata));
                    else if (kind[idx] == K_IRET)
                        check(dut.u_rv64im_core.rf_wdata === 64'(retired - 1),
                              $sformatf("instret read %0d, but %0d instructions precede it",
                                        dut.u_rv64im_core.rf_wdata, retired - 1));
                    else if (kind[idx] == K_NOWB)
                        check(dut.u_rv64im_core.rf_we === 1'b0,
                              $sformatf("phase %0d PC %h inst %h wrote a register unexpectedly", phase_of[idx], idx*4, inst));
                    if (idx == irq_at) tm_irq <= 1'b1;
                    if (idx == marker_index) completed = 1'b1;
                end
            end

            if (dut.u_rv64im_core.trap_accept === 1'b1) begin
                if (dut.u_rv64im_core.trap_cause[63] === 1'b1) begin
                    irq_taken = irq_taken + 1;
                    tm_irq <= 1'b0;
                end
                else begin
                    traps = traps + 1;
                    if (dut.u_rv64im_core.trap_pc === FAR)
                        check(dut.u_rv64im_core.trap_cause === 64'd1, "fetch access fault must report cause 1");
                    else begin
                        idx = dut.u_rv64im_core.trap_pc >> 2;
                        check(idx >= 0 && idx < count && kind[idx] == K_TRAP &&
                              dut.u_rv64im_core.trap_cause === (phase_of[idx] == 8 ? 64'd11 : exp_value[idx]),
                              $sformatf("phase %0d unexpected trap: PC %h cause %0d",
                                        (idx >= 0 && idx < count) ? phase_of[idx] : -1,
                                        dut.u_rv64im_core.trap_pc, dut.u_rv64im_core.trap_cause));
                        if (idx >= 0 && idx < count) seen[idx] = seen[idx] + 1;
                    end
                end
            end

            // bus activity and request stability while stalled
            if (i_stall && (imem_req_valid !== 1'b1 || imem_req_addr !== i_addr))
                stability_errors = stability_errors + 1;
            if (d_stall && (dmem_req_valid !== 1'b1 || dmem_req_addr !== d_addr || dmem_req_write !== d_write ||
                            dmem_req_wdata !== d_data || dmem_req_strb !== d_strb))
                stability_errors = stability_errors + 1;
            i_stall = imem_req_valid === 1'b1 && imem_req_ready === 1'b0;
            d_stall = dmem_req_valid === 1'b1 && dmem_req_ready === 1'b0;
            i_addr = imem_req_addr;
            d_addr = dmem_req_addr; d_write = dmem_req_write; d_data = dmem_req_wdata; d_strb = dmem_req_strb;

            if (dmem_req_valid === 1'b1 && dmem_req_ready === 1'b1) dmem_reqs = dmem_reqs + 1;
            if (dmem_rsp_valid === 1'b1) dmem_rsps = dmem_rsps + 1;
            if ((dmem_rsp_valid === 1'b1 && dmem_rsp_error !== 1'b0) ||
                (imem_rsp_valid === 1'b1 && imem_rsp_ready === 1'b1 && imem_rsp_error !== 1'b0))
                bus_errors = bus_errors + 1;

            if (dmem_rsp_valid === 1'b1 && dmem_rsp_error === 1'b1) dmem_errors = dmem_errors + 1;
            if (dut.u_rv64im_core.md_stall_selected    === 1'b1) md_cycles      = md_cycles + 1;
            if (dut.u_rv64im_core.load_use_hazard      === 1'b1) loaduse_cycles = loaduse_cycles + 1;
            if (dut.u_rv64im_core.csr_hazard           === 1'b1) csr_cycles     = csr_cycles + 1;
            if (dut.u_rv64im_core.ex_redirect_selected === 1'b1) redirects      = redirects + 1;
            if (dut.u_rv64im_core.ex_operand_stall     === 1'b1) opstall        = opstall + 1;
            if (dut.u_rv64im_core.id_ex_q.valid === 1'b1) begin
                if (dut.u_rv64im_core.fwdA_sel === 2'b01 || dut.u_rv64im_core.fwdB_sel === 2'b01) fwd_exmem = fwd_exmem + 1;
                if (dut.u_rv64im_core.fwdA_sel === 2'b10 || dut.u_rv64im_core.fwdB_sel === 2'b10) fwd_memwb = fwd_memwb + 1;
                if (exlog != 0)
                    $display("[EX] cyc=%0d pc=%h inst=%h fwdA=%0d fwdB=%0d result=%h", cycles,
                             dut.u_rv64im_core.id_ex_q.pc, dut.u_rv64im_core.id_ex_q.inst,
                             dut.u_rv64im_core.fwdA_sel, dut.u_rv64im_core.fwdB_sel,
                             dut.u_rv64im_core.ex_mem_candidate.ex_result);
            end
        end
    end

    // ============================================================
    // MAIN
    // ============================================================
    initial begin : MAIN_TEST
        integer k;

        build_program();

        #1;   // after the DUT memory initial blocks
        for (k = 0; k < 4096; k = k + 1) begin
            dut.u_mem_subsystem.u_imem_wrap.imem[k] = 64'h0000001300000013;
            dut.u_mem_subsystem.u_dmem_wrap.dmem[k] = 64'd0;
        end
        for (k = 0; k < count; k = k + 2)
            dut.u_mem_subsystem.u_imem_wrap.imem[k/2] =
                {(k+1 < count) ? image[k+1] : 32'h00000013, image[k]};

        $display("\n=============== RV64IM + Zicsr DIRECTED REGRESSION ===============");
        $display("Program: %0d instructions   Mode: %s", count, b2b ? string'("BACK-TO-BACK (not available in v3.0)") : string'("NATIVE FETCH"));

        repeat (5) @(posedge clk);
        @(negedge clk);
        rst = 1'b0;

        // stop on completion, timeout, or a run that has clearly gone wrong
        k = 0;
        while (!completed && k < WATCHDOG_CYCLES && fail_count < 30) begin
            @(posedge clk);
            k = k + 1;
        end

        repeat (20) @(posedge clk);     // let the store buffer drain

        check(completed, "program did not complete (if it looped after ECALL, check MRET decode)");

        for (k = 0; k < count; k = k + 1)
            if (completed && (kind[k] == K_NOWB || kind[k] == K_WB || kind[k] == K_IRET || kind[k] == K_TRAP) && k <= marker_index)
                check(seen[k] == 1, $sformatf("phase %0d PC %h inst %h executed %0d times, expected 1",
                                              phase_of[k], k*4, image[k], seen[k]));

        check(traps == exp_traps + 1, $sformatf("expected %0d traps, saw %0d", exp_traps + 1, traps));
        check(dut.u_rv64im_core.u_id_stage.u_regfile.registers[0] === 64'd0, "x0 is not zero");
        check(dut.u_mem_subsystem.u_dmem_wrap.dmem[0] === 64'h0000_0000_0000_007F, "DMEM[0] after SB");
        check(dut.u_mem_subsystem.u_dmem_wrap.dmem[1] === 64'hFFFF_FFFF_FFFF_FFFF, "DMEM[1] after SD");
        check(dut.u_mem_subsystem.u_dmem_wrap.dmem[2] === 64'h8000_0000_0000_FFFF, "DMEM[2] after SH and SW");
        check(dut.u_rv64im_core.u_csr_trap_top.u_csr_regfile.mscratch_q === 64'd6, "final MSCRATCH");
        check(md_cycles > 0, "M unit never stalled the pipeline");
        check(redirects > 0, "no redirect happened");
        check(dmem_reqs - dmem_rsps <= 1 && dmem_reqs >= dmem_rsps, $sformatf("%0d DMEM requests but %0d responses", dmem_reqs, dmem_rsps));
        check(stability_errors == 0, "a bus request changed while stalled");
        check(dmem_errors == 0, $sformatf("range faults must be caught in MEM, but D-MEM returned %0d errors", dmem_errors));

        $display("\n--------------------------- SUMMARY ------------------------------");
        $display("Completed           : %s", completed ? "YES" : "NO");
        $display("Checks passed/failed: %0d / %0d", pass_count, fail_count);
        $display("Cycles / retired    : %0d / %0d", cycles, retired);
        if (retired > 0) $display("CPI                 : %.2f", real'(cycles) / real'(retired));
        $display("M stall cycles      : %0d", md_cycles);
        $display("Redirects / traps   : %0d / %0d", redirects, traps);
        $display("DMEM requests       : %0d", dmem_reqs);
        $display("Forwards EX/MEM, MEM/WB : %0d, %0d", fwd_exmem, fwd_memwb);
        $display("Operand stall cycles: %0d", opstall);
        $display("Timer interrupt     : %s", irq_taken > 0 ? string'("TAKEN") : string'("NOT TAKEN (not supported by the core)"));
        $display("Load-use detections : %0d%s", loaduse_cycles,
                 loaduse_cycles == 0 ? string'("  (NOT COVERED: run again with +B2B)") : "");
        $display("CSR interlocks      : %0d%s", csr_cycles, csr_cycles == 0 ? string'("  (NOT COVERED: run again with +B2B)") : "");
        $display("RESULT              : %s", (fail_count == 0 && completed) ? "PASSED" : "FAILED");
        $display("------------------------------------------------------------------");
        $finish;
    end

endmodule
