module ex_stage #(
    parameter int XLEN = 64
)(
    input logic clk,
    input logic rst,
    // ID/EX input
    input pipe_pkg::id_ex_t id_ex_in,
    input logic operands_ready,
    // Kill from older pipeline control
    input logic ex_kill,
    // Forwarding sources
    input pipe_pkg::ex_mem_t ex_mem_forward,
    input pipe_pkg::mem_wb_t mem_wb_forward,
    input ctrl_pkg::fwd_sel_t fwd_sel_rs1,
    input ctrl_pkg::fwd_sel_t fwd_sel_rs2,
    // CSR read interface
    output logic [11:0] csr_read_addr,
    input logic [XLEN-1:0] csr_read_data,
    // CSR access legality
    input logic csr_access_illegal,
    // EX-to-MEM advancement handshake
    input logic ex_advance,
    // EX/MEM candidate
    output pipe_pkg::ex_mem_t ex_mem_out,
    // Control-flow redirect request
    output logic redirect_valid,
    output logic [XLEN-1:0] redirect_target,
    // Exception output
    output pipe_pkg::exception_t exc_out,
    // M-extension stall
    output logic md_stall
);
    import rv64_pkg::*;
    import ctrl_pkg::*;
    import pipe_pkg::*;
    // ============================================================
    // 1. INTERNAL SIGNALS
    // ============================================================
    logic is_md;
    logic is_memory;
    logic is_jump;
    logic is_csr;
    logic instruction_valid;
    // Forwarding
    logic [XLEN-1:0] forwarded_rs1;
    logic [XLEN-1:0] forwarded_rs2;
    logic [XLEN-1:0] ex_mem_forward_data;
    logic [XLEN-1:0] mem_wb_forward_data;
    // ALU
    logic [XLEN-1:0] alu_operand_a;
    logic [XLEN-1:0] alu_operand_b;
    logic [XLEN-1:0] alu_result;
    // Effective address
    logic [XLEN-1:0] effective_addr;
    // Branch
    logic branch_eq;
    logic branch_lt;
    logic branch_ltu;
    logic [XLEN-1:0] control_target;
    logic [XLEN-1:0] link_address;
    logic transfer_taken;
    logic target_misaligned;
    logic [XLEN-1:0] branch_redirect_target;
    logic branch_redirect_valid;
    // Exceptions
    exception_t target_exception;
    exception_t branch_exception;
    exception_t csr_exception;
    exception_t final_exception;
    // CSR
    logic [XLEN-1:0] csr_old_value;
    logic [XLEN-1:0] csr_new_value;
    logic csr_write_en;
    // M-extension interface
    logic md_start;
    logic md_request_accept;
    logic md_busy;
    logic md_done;
    logic [XLEN-1:0] md_result;
    // M-extension transaction state
    logic md_issued_q;
    logic md_complete_q;
    logic [XLEN-1:0] md_result_q;
    logic md_discard_q;
    logic md_result_available;
    logic [XLEN-1:0] md_result_selected;
    // EX result
    logic [XLEN-1:0] ex_result;
    logic ex_result_ready;
    // Safe control
    ctrl_t ex_ctrl_safe;
    // ============================================================
    // 2. INSTRUCTION CLASSIFICATION
    // ============================================================
    assign instruction_valid = id_ex_in.valid;
    assign is_md =
        (id_ex_in.ctrl.md_op != MD_NONE);
    assign is_memory =
        (id_ex_in.ctrl.mem_op != MEM_NONE);
    assign is_jump =
        id_ex_in.ctrl.is_jal ||
        id_ex_in.ctrl.is_jalr;
    assign is_csr =
        id_ex_in.ctrl.csr_enable;
    // ============================================================
    // 3. EX/MEM FORWARDING DATA
    // ============================================================
    always_comb begin
        ex_mem_forward_data = '0;
        if (ex_mem_forward.valid) begin
            case (ex_mem_forward.ctrl.wb_sel)
                WB_EX_RESULT:
                    ex_mem_forward_data =
                        ex_mem_forward.ex_result;
                WB_PC_PLUS_4:
                    ex_mem_forward_data =
                        ex_mem_forward.pc_plus_4;
                WB_CSR_OLD:
                    ex_mem_forward_data =
                        ex_mem_forward.csr_old;
                WB_MEM_RESULT:
                    ex_mem_forward_data = '0;
                default:
                    ex_mem_forward_data = '0;
            endcase
        end
    end
    // ============================================================
    // 4. MEM/WB FORWARDING DATA
    // ============================================================
    always_comb begin
        mem_wb_forward_data = '0;
        if (mem_wb_forward.valid) begin
            case (mem_wb_forward.wb_sel)
                WB_EX_RESULT:
                    mem_wb_forward_data =
                        mem_wb_forward.ex_result;
                WB_MEM_RESULT:
                    mem_wb_forward_data =
                        mem_wb_forward.load_data;
                WB_PC_PLUS_4:
                    mem_wb_forward_data =
                        mem_wb_forward.pc_plus_4;
                WB_CSR_OLD:
                    mem_wb_forward_data =
                        mem_wb_forward.csr_old;
                default:
                    mem_wb_forward_data = '0;
            endcase
        end
    end
    // ============================================================
    // 5. RS1 FORWARDING
    // ============================================================
    fwd_mux #(
        .XLEN(XLEN)
    ) u_rs1_fwd_mux (
        .rf_data     (id_ex_in.rs1_val),
        .ex_mem_data (ex_mem_forward_data),
        .mem_wb_data (mem_wb_forward_data),
        .fwd_sel     (fwd_sel_rs1),
        .fwd_data    (forwarded_rs1)
    );
    // ============================================================
    // 6. RS2 FORWARDING
    // ============================================================
    fwd_mux #(
        .XLEN(XLEN)
    ) u_rs2_fwd_mux (
        .rf_data     (id_ex_in.rs2_val),
        .ex_mem_data (ex_mem_forward_data),
        .mem_wb_data (mem_wb_forward_data),
        .fwd_sel     (fwd_sel_rs2),
        .fwd_data    (forwarded_rs2)
    );
    // ============================================================
    // 7. ALU OPERAND SELECTION
    // ============================================================
    operand_mux #(
        .XLEN(XLEN)
    ) u_operand_mux (
        .rs1_data  (forwarded_rs1),
        .rs2_data  (forwarded_rs2),
        .imm       (id_ex_in.imm),
        .pc        (id_ex_in.pc),
        .alu_src_a (id_ex_in.ctrl.alu_src_a),
        .alu_src_b (id_ex_in.ctrl.alu_src_b),
        .operand_a (alu_operand_a),
        .operand_b (alu_operand_b)
    );
    // ============================================================
    // 8. ALU
    // ============================================================
    alu #(
        .XLEN(XLEN)
    ) u_alu (
        .operand_a  (alu_operand_a),
        .operand_b  (alu_operand_b),
        .alu_op     (id_ex_in.ctrl.alu_op),
        .word_op    (id_ex_in.ctrl.word_op),
        .alu_result (alu_result)
    );
    // ============================================================
    // 9. EFFECTIVE ADDRESS GENERATION
    // ============================================================
    ea_gen #(
        .XLEN(XLEN)
    ) u_ea_gen (
        .rs1_data       (forwarded_rs1),
        .imm            (id_ex_in.imm),
        .effective_addr (effective_addr)
    );
    // ============================================================
    // 10. BRANCH COMPARATOR
    // ============================================================
    branch_cmp #(
        .XLEN(XLEN)
    ) u_branch_cmp (
        .rs1_data (forwarded_rs1),
        .rs2_data (forwarded_rs2),
        .eq       (branch_eq),
        .lt       (branch_lt),
        .ltu      (branch_ltu)
    );
    // ============================================================
    // 11. CONTROL TRANSFER TARGET
    // ============================================================
    target_adder #(
        .XLEN(XLEN)
    ) u_target_adder (
        .pc       (id_ex_in.pc),
        .rs1_data (forwarded_rs1),
        .imm      (id_ex_in.imm),
        .is_jalr  (id_ex_in.ctrl.is_jalr),
        .target   (control_target)
    );
    // ============================================================
    // 12. TARGET ALIGNMENT CHECK
    // ============================================================
    target_align_check #(
        .XLEN(XLEN)
    ) u_target_align_check (
        .target           (control_target),
        .transfer_taken   (transfer_taken),
        .misaligned       (target_misaligned),
        .target_exception (target_exception)
    );
    // ============================================================
    // 13. BRANCH AND JUMP CONTROL
    // ============================================================
    branch_unit #(
        .XLEN(XLEN)
    ) u_branch_unit (
        .valid (
            instruction_valid &&
            !ex_kill &&
            (operands_ready || id_ex_in.exc.valid)
        ),
        .exc_in             (id_ex_in.exc),
        .branch_op          (id_ex_in.ctrl.branch_op),
        .is_jal             (id_ex_in.ctrl.is_jal),
        .is_jalr            (id_ex_in.ctrl.is_jalr),
        .eq                 (branch_eq),
        .lt                 (branch_lt),
        .ltu                (branch_ltu),
        .target             (control_target),
        .target_misaligned  (target_misaligned),
        .target_exception   (target_exception),
        .transfer_taken     (transfer_taken),
        .redirect_valid     (branch_redirect_valid),
        .redirect_target    (branch_redirect_target),
        .exc_out            (branch_exception)
    );
    // ============================================================
    // 14. LINK ADDRESS
    // ============================================================
    link_adder #(
        .XLEN(XLEN)
    ) u_link_adder (
        .pc           (id_ex_in.pc),
        .link_address (link_address)
    );
    // ============================================================
    // 15. CSR READ ADDRESS
    // ============================================================
    assign csr_read_addr = id_ex_in.csr_addr;
    // ============================================================
    // 16. CSR ILLEGAL ACCESS EXCEPTION
    // ============================================================
    always_comb begin
        csr_exception = '0;
        if (instruction_valid &&
            !ex_kill &&
            is_csr &&
            csr_access_illegal) begin
            csr_exception.valid = 1'b1;
            csr_exception.cause = XLEN'(2);
            csr_exception.tval  = XLEN'(id_ex_in.inst);
        end
    end
    // ============================================================
    // 17. FINAL EXCEPTION SELECTION
    // ============================================================
    always_comb begin
        final_exception = '0;
        if (instruction_valid && !ex_kill) begin
            if (id_ex_in.exc.valid)
                final_exception = id_ex_in.exc;
            else if (branch_exception.valid)
                final_exception = branch_exception;
            else if (csr_exception.valid)
                final_exception = csr_exception;
        end
    end
    assign exc_out = final_exception;
    // ============================================================
    // 18. CSR OPERATION UNIT
    // ============================================================
    csr_op_unit #(
        .XLEN(XLEN)
    ) u_csr_op_unit (
        .instr_valid (
            instruction_valid &&
            !ex_kill &&
            operands_ready
        ),
        .exception_valid  (final_exception.valid),
        .csr_old          (csr_read_data),
        .rs1_data         (forwarded_rs1),
        .rs1_idx          (id_ex_in.rs1),
        .csr_op           (id_ex_in.ctrl.csr_op),
        .csr_use_imm      (id_ex_in.ctrl.csr_use_imm),
        .csr_read_enable  (id_ex_in.ctrl.csr_read_enable),
        .csr_write_enable (id_ex_in.ctrl.csr_write_enable),
        .csr_old_value    (csr_old_value),
        .csr_new_value    (csr_new_value),
        .csr_write_en     (csr_write_en)
    );
    // ============================================================
    // 19. M-EXTENSION REQUEST GENERATION
    // ============================================================
    assign md_start =
        instruction_valid &&
        !ex_kill &&
        !final_exception.valid &&
        operands_ready &&
        is_md &&
        !md_issued_q &&
        !md_discard_q &&
        !md_busy;
    // ============================================================
    // 20. M-EXTENSION UNIT
    // ============================================================
    muldiv_unit #(
        .XLEN(XLEN)
    ) u_muldiv_unit (
        .clk            (clk),
        .rst            (rst),
        .start          (md_start),
        .md_op          (id_ex_in.ctrl.md_op),
        .word_op        (id_ex_in.ctrl.word_op),
        .operand_a      (forwarded_rs1),
        .operand_b      (forwarded_rs2),
        .busy           (md_busy),
        .done           (md_done),
        .result         (md_result),
        .request_accept (md_request_accept)
    );
    // ============================================================
    // 21. M-EXTENSION RESULT AVAILABILITY
    // ============================================================
    assign md_result_available =
        md_issued_q &&
        !md_discard_q &&
        (md_done || md_complete_q);
    assign md_result_selected =
        (md_issued_q && !md_discard_q && md_done)
        ? md_result
        : md_result_q;
    // ============================================================
    // 22. EX RESULT MUX
    // ============================================================
    ex_result_mux #(
        .XLEN(XLEN)
    ) u_ex_result_mux (
        .alu_result      (alu_result),
        .md_result       (md_result_selected),
        .effective_addr  (effective_addr),
        .link_address    (link_address),
        .csr_old_value   (csr_old_value),
        .is_md           (is_md),
        .is_memory       (is_memory),
        .is_jump         (is_jump),
        .is_csr          (is_csr),
        .ex_result       (ex_result)
    );
    // ============================================================
    // 23. M-EXTENSION STALL CONTROL
    // ============================================================
    assign md_stall =
        instruction_valid &&
        !ex_kill &&
        !final_exception.valid &&
        operands_ready &&
        is_md &&
        !md_result_available;
    // ============================================================
    // 24. EX RESULT READINESS
    // ============================================================
    assign ex_result_ready =
        instruction_valid &&
        !ex_kill &&
        (
            final_exception.valid ||
            (
                operands_ready &&
                (!is_md || md_result_available)
            )
        );
    // ============================================================
    // 25. M-EXTENSION RESULT RETENTION AND KILL HANDLING
    // ============================================================
    always_ff @(posedge clk) begin
        if (rst) begin
            md_issued_q   <= 1'b0;
            md_complete_q <= 1'b0;
            md_result_q   <= '0;
            md_discard_q  <= 1'b0;
        end
        else begin
            // Killed instruction
            if (ex_kill) begin
                md_issued_q   <= 1'b0;
                md_complete_q <= 1'b0;
                md_result_q   <= '0;
                // An accepted unfinished operation must drain.
                if (md_issued_q && !md_done)
                    md_discard_q <= 1'b1;
                else if (md_discard_q &&
                         (md_done || !md_busy))
                    md_discard_q <= 1'b0;
            end
            // Previously killed operation is draining
            else if (md_discard_q) begin
                if (md_done || !md_busy)
                    md_discard_q <= 1'b0;
            end
            else begin
                // Mark issued only after actual acceptance.
                if (md_request_accept)
                    md_issued_q <= 1'b1;
                // Retain result if EX/MEM cannot accept it.
                if (md_issued_q &&
                    md_done &&
                    !ex_advance) begin
                    md_result_q   <= md_result;
                    md_complete_q <= 1'b1;
                end
                // Clear transaction state when instruction advances.
                if (ex_advance &&
                    ex_result_ready &&
                    instruction_valid) begin
                    md_issued_q   <= 1'b0;
                    md_complete_q <= 1'b0;
                    md_result_q   <= '0;
                end
            end
        end
    end
    // ============================================================
    // 26. EXCEPTION-SAFE CONTROL
    // ============================================================
    always_comb begin
        ex_ctrl_safe = id_ex_in.ctrl;
        if (final_exception.valid || ex_kill)
            ex_ctrl_safe = CTRL_NOP;
    end
    // ============================================================
    // 27. CONTROL-FLOW REDIRECT REQUEST
    // ============================================================
    // This is a request, not an accepted redirect.
    // pipeline_ctrl decides whether it can be accepted.
    assign redirect_valid =
        branch_redirect_valid &&
        instruction_valid &&
        ex_result_ready &&
        !ex_kill &&
        !final_exception.valid;
    assign redirect_target =
        redirect_valid ? branch_redirect_target : '0;
    // ============================================================
    // 28. EX/MEM CANDIDATE OUTPUT
    // ============================================================
    always_comb begin
        ex_mem_out = '0;
        // Instruction identity
        ex_mem_out.valid = ex_result_ready;
        ex_mem_out.pc    = id_ex_in.pc;
        ex_mem_out.inst  = id_ex_in.inst;
        ex_mem_out.rd    = id_ex_in.rd;
        // Control
        ex_mem_out.ctrl = ex_ctrl_safe;
        // Results
        ex_mem_out.ex_result = ex_result;
        ex_mem_out.pc_plus_4 = link_address;
        // Forwarded RS2 is store data
        ex_mem_out.store_data = forwarded_rs2;
        // Memory operation information
        ex_mem_out.mem_funct3 = id_ex_in.inst[14:12];
        // CSR information
        ex_mem_out.csr_addr = id_ex_in.csr_addr;
        ex_mem_out.csr_old  = csr_old_value;
        ex_mem_out.csr_new  = csr_new_value;
        ex_mem_out.csr_write_en =
            csr_write_en &&
            !final_exception.valid &&
            !ex_kill;
        // Memory transaction tracking is initialized in MEM
        ex_mem_out.mem_txn_started = 1'b0;
        ex_mem_out.mem_txn_done    = 1'b0;
        ex_mem_out.mem_txn_error   = 1'b0;
        // Exception information
        ex_mem_out.exc = final_exception;
    end
endmodule
