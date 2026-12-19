module hazard_unit (
    // ------------------------------------------------
    // Decode-stage instruction information
    // ------------------------------------------------
    input logic decode_valid,
    input logic decode_uses_rs1,
    input logic decode_uses_rs2,
    input rv64_pkg::reg_idx_t decode_rs1,
    input rv64_pkg::reg_idx_t decode_rs2,
    // ------------------------------------------------
    // ID/EX pipeline register
    // ------------------------------------------------
    input pipe_pkg::id_ex_t id_ex,
    // ------------------------------------------------
    // Older pipeline instructions
    // ------------------------------------------------
    input pipe_pkg::ex_mem_t ex_mem,
    input pipe_pkg::mem_wb_t mem_wb,
    // ------------------------------------------------
    // Forwarding result availability
    // ------------------------------------------------
    input logic ex_mem_result_ready,
    input logic mem_wb_result_ready,
    input logic load_result_ready,
    // ------------------------------------------------
    // CSR decode information
    // ------------------------------------------------
    input logic decode_csr_enable,
    input logic decode_csr_read_enable,
    input logic [11:0] decode_csr_addr,
    // ------------------------------------------------
    // Forwarding selections
    // ------------------------------------------------
    output ctrl_pkg::fwd_sel_t fwdA_sel,
    output ctrl_pkg::fwd_sel_t fwdB_sel,
    // Operand readiness
    output logic fwdA_ready,
    output logic fwdB_ready,
    output logic operands_ready,
    output logic ex_operand_stall,
    // ------------------------------------------------
    // Hazard status
    // ------------------------------------------------
    output logic load_use_hazard,
    output logic csr_hazard,
    output logic decode_hazard
);
    import ctrl_pkg::*;
    import pipe_pkg::*;
    // =================================================
    // 1. FORWARDING UNIT
    // =================================================
    forwarding_unit u_forwarding_unit (
        .rs1                 (id_ex.rs1),
        .rs2                 (id_ex.rs2),
        .uses_rs1            (id_ex.ctrl.uses_rs1),
        .uses_rs2            (id_ex.ctrl.uses_rs2),
        .ex_mem_valid        (ex_mem.valid),
        .ex_mem_reg_write    (ex_mem.ctrl.reg_write),
        .ex_mem_rd           (ex_mem.rd),
        .ex_mem_result_ready (ex_mem_result_ready),
        .mem_wb_valid        (mem_wb.valid),
        .mem_wb_reg_write    (mem_wb.reg_write),
        .mem_wb_rd           (mem_wb.rd),
        .mem_wb_result_ready (mem_wb_result_ready),
        .fwdA_sel            (fwdA_sel),
        .fwdB_sel            (fwdB_sel),
        .fwdA_ready          (fwdA_ready),
        .fwdB_ready          (fwdB_ready)
    );
    assign operands_ready =
        fwdA_ready && fwdB_ready;
    assign ex_operand_stall =
        id_ex.valid && !operands_ready;
    // =================================================
    // 2. LOAD-USE HAZARD DETECTION
    // =================================================
    load_use_detect u_load_use_detect (
        .load_valid        (id_ex.valid),
        .load_reg_write    (id_ex.ctrl.reg_write),
        .load_is_load      (id_ex.ctrl.mem_op == MEM_LOAD),
        .load_rd           (id_ex.rd),
        .decode_valid      (decode_valid),
        .uses_rs1          (decode_uses_rs1),
        .uses_rs2          (decode_uses_rs2),
        .rs1               (decode_rs1),
        .rs2               (decode_rs2),
        .load_result_ready (load_result_ready),
        .load_use_hazard   (load_use_hazard)
    );
    // =================================================
    // 3. CSR INTERLOCK
    // =================================================
    csr_interlock u_csr_interlock (
        // Younger instruction in ID
        .decode_valid           (decode_valid),
        .decode_csr_enable      (decode_csr_enable),
        .decode_csr_read_enable (decode_csr_read_enable),
        .decode_csr_addr        (decode_csr_addr),
        // Older instruction in ID/EX
        .id_ex_valid            (id_ex.valid),
        .id_ex_csr_write_en     (id_ex.ctrl.csr_write_enable),
        .id_ex_csr_addr         (id_ex.csr_addr),
        .id_ex_exception       (id_ex.exc.valid),
        .id_ex_mret             (id_ex.ctrl.is_mret),
        // Older instruction in EX/MEM
        .ex_mem_valid           (ex_mem.valid),
        .ex_mem_csr_write_en    (ex_mem.csr_write_en),
        .ex_mem_csr_addr        (ex_mem.csr_addr),
        .ex_mem_exception       (ex_mem.exc.valid),
        .ex_mem_mret            (ex_mem.ctrl.is_mret),
        // Older instruction in MEM/WB
        .mem_wb_valid           (mem_wb.valid),
        .mem_wb_csr_write_en    (mem_wb.csr_write_en),
        .mem_wb_csr_addr        (mem_wb.csr_addr),
        .mem_wb_exception       (mem_wb.exc.valid),
        .mem_wb_mret            (mem_wb.is_mret),
        .csr_interlock          (csr_hazard)
    );
    // =================================================
    // 4. COMBINED DECODE HAZARD
    // =================================================
    assign decode_hazard =
        load_use_hazard || csr_hazard;
endmodule
