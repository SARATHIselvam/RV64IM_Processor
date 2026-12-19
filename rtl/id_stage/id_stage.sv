module id_stage (
    input logic clk,
    input logic rst,
    // ------------------------------------------------
    // IF/ID pipeline register input
    // ------------------------------------------------
    input pipe_pkg::if_id_t if_id,
    // ------------------------------------------------
    // Register-file writeback interface
    // ------------------------------------------------
    input logic wb_rd_we,
    input rv64_pkg::reg_idx_t wb_rd,
    input rv64_pkg::xlen_t wb_rd_data,
    // ------------------------------------------------
    // ID/EX pipeline register output
    // ------------------------------------------------
    output pipe_pkg::id_ex_t id_ex,
    // ------------------------------------------------
    // Decode metadata for hazard detection
    // ------------------------------------------------
    output logic decode_valid,
    output logic decode_uses_rs1,
    output logic decode_uses_rs2,
    output rv64_pkg::reg_idx_t decode_rs1,
    output rv64_pkg::reg_idx_t decode_rs2,
    // ------------------------------------------------
    // CSR decode metadata
    // ------------------------------------------------
    output logic decode_csr_enable,
    output logic decode_csr_read_enable,
    output logic [11:0] decode_csr_addr
);
    import rv64_pkg::*;
    import ctrl_pkg::*;
    import pipe_pkg::*;
    // =================================================
    // INTERNAL SIGNALS
    // =================================================
    decoded_instr_t decoded;
    ctrl_t ctrl_raw;
    xlen_t imm;
    xlen_t rs1_data;
    xlen_t rs2_data;
    xlen_t rs1_final;
    xlen_t rs2_final;
    logic illegal;
    exception_t id_exception;
    logic ecall;
    logic ebreak;
    // =================================================
    // MACHINE-MODE EXCEPTION CAUSES
    // =================================================
    localparam xlen_t CAUSE_BREAKPOINT =
        64'd3;
    localparam xlen_t CAUSE_ILLEGAL_INSTRUCTION =
        64'd2;
    localparam xlen_t CAUSE_ECALL_FROM_M_MODE =
        64'd11;
    // =================================================
    // INSTRUCTION DECODER
    // =================================================
    instr_decoder u_instr_decoder (
        .inst    (if_id.inst),
        .decoded (decoded)
    );
    // =================================================
    // CONTROL GENERATION
    // =================================================
    control_gen u_control_gen (
        .decoded (decoded),
        .ctrl    (ctrl_raw)
    );
    // =================================================
    // ILLEGAL INSTRUCTION DETECTION
    // =================================================
    illegal_detect u_illegal_detect (
        .inst    (if_id.inst),
        .decoded (decoded),
        .illegal (illegal)
    );
    // =================================================
    // IMMEDIATE GENERATION
    // =================================================
    imm_gen u_imm_gen (
        .inst        (if_id.inst),
        .instr_class (decoded.instr_class),
        .imm         (imm)
    );
    // =================================================
    // REGISTER FILE
    // =================================================
    regfile u_regfile (
        .clk     (clk),
        .rst     (rst),
        .rs1      (decoded.rs1),
        .rs1_data (rs1_data),
        .rs2      (decoded.rs2),
        .rs2_data (rs2_data),
        .rd_we   (wb_rd_we),
        .rd      (wb_rd),
        .rd_data (wb_rd_data)
    );
    // =================================================
    // WB-TO-ID BYPASS
    // =================================================
    always_comb begin
        // Default: use register-file values
        rs1_final = rs1_data;
        rs2_final = rs2_data;
        // Forward WB result to source operand 1
        if (wb_rd_we &&
            (wb_rd != '0) &&
            (wb_rd == decoded.rs1) &&
            (decoded.rs1 != '0)) begin
            rs1_final = wb_rd_data;
        end
        // Forward WB result to source operand 2
        if (wb_rd_we &&
            (wb_rd != '0) &&
            (wb_rd == decoded.rs2) &&
            (decoded.rs2 != '0)) begin
            rs2_final = wb_rd_data;
        end
    end
    // =================================================
    // ECALL / EBREAK RECOGNITION
    // =================================================
    always_comb begin
        ecall  = (if_id.inst == 32'h0000_0073);
        ebreak = (if_id.inst == 32'h0010_0073);
    end
    // =================================================
    // ID-STAGE EXCEPTION GENERATION
    // =================================================
    always_comb begin
        id_exception = '0;
        if (if_id.valid && !rst) begin
            // Priority 1: instruction-fetch exception
            if (if_id.exc.valid) begin
                id_exception = if_id.exc;
            end
            // Priority 2: illegal instruction
            else if (illegal) begin
                id_exception.valid = 1'b1;
                id_exception.cause = CAUSE_ILLEGAL_INSTRUCTION;
                id_exception.tval  = xlen_t'(if_id.inst);
            end
            // Priority 3: breakpoint
            else if (ebreak) begin
                id_exception.valid = 1'b1;
                id_exception.cause = CAUSE_BREAKPOINT;
                id_exception.tval  = '0;
            end
            // Priority 4: ECALL from machine mode
            else if (ecall) begin
                id_exception.valid = 1'b1;
                id_exception.cause = CAUSE_ECALL_FROM_M_MODE;
                id_exception.tval  = '0;
            end
        end
    end
    // =================================================
    // DECODE METADATA FOR HAZARD UNIT
    // =================================================
    always_comb begin
        // An exceptional instruction must not participate
        // in normal operand or CSR hazard detection.
        decode_valid = if_id.valid &&
                       !rst &&
                       !id_exception.valid;
        decode_uses_rs1 = decode_valid &&
                          ctrl_raw.uses_rs1;
        decode_uses_rs2 = decode_valid &&
                          ctrl_raw.uses_rs2;
        decode_rs1 = decoded.rs1;
        decode_rs2 = decoded.rs2;
        // CSR access information
        decode_csr_enable = decode_valid &&
                            ctrl_raw.csr_enable;
        decode_csr_read_enable = decode_valid &&
                                 ctrl_raw.csr_read_enable;
        decode_csr_addr = decoded.csr_addr;
    end
    // =================================================
    // ID/EX INPUT GENERATION
    // =================================================
    always_comb begin
        id_ex = '0;
        if (if_id.valid && !rst) begin
            // -----------------------------------------
            // Basic pipeline information
            // -----------------------------------------
            id_ex.valid = 1'b1;
            id_ex.pc   = if_id.pc;
            id_ex.inst = if_id.inst;
            // -----------------------------------------
            // Register indices
            // -----------------------------------------
            id_ex.rs1 = decoded.rs1;
            id_ex.rs2 = decoded.rs2;
            id_ex.rd  = decoded.rd;
            // -----------------------------------------
            // Register-file operands
            // Including WB-to-ID bypass
            // -----------------------------------------
            id_ex.rs1_val = rs1_final;
            id_ex.rs2_val = rs2_final;
            // -----------------------------------------
            // Immediate
            // -----------------------------------------
            id_ex.imm = imm;
            // -----------------------------------------
            // CSR address
            // -----------------------------------------
            id_ex.csr_addr = decoded.csr_addr;
            // -----------------------------------------
            // Exception metadata
            // -----------------------------------------
            id_ex.exc = id_exception;
            // -----------------------------------------
            // Control signals
            // -----------------------------------------
            if (id_exception.valid) begin
                id_ex.ctrl = CTRL_NOP;
            end
            else begin
                id_ex.ctrl = ctrl_raw;
            end
        end
    end
endmodule
