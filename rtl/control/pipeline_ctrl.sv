module pipeline_ctrl (
    // Global control
    input logic rst,
    // Architectural event requests
    input logic mem_trap_valid,
    input logic ex_redirect_valid,
    input logic mret_valid,
    // EX redirect target type
    input ctrl_pkg::pc_sel_t ex_redirect_pc_sel,
    // Pipeline stall requests
    input logic mem_block,
    input logic md_stall,
    input logic ex_operand_stall,
    input logic decode_hazard,
    // Event arbitration outputs
    output ctrl_pkg::pipeline_event_t selected_event,
    output logic trap_selected,
    output logic ex_redirect_selected,
    output logic mem_block_selected,
    output logic md_stall_selected,
    output logic ex_operand_stall_selected,
    output logic decode_hazard_selected,
    output logic normal_selected,
    output logic ex_kill,
    // Enables and holds
    output logic pc_enable,
    output logic if_id_enable,
    output logic id_ex_hold,
    output logic ex_mem_hold,
    output logic mem_wb_hold,
    // Advancement indicators
    output logic ex_advance,
    output logic mem_advance,
    // Pipeline flushes
    output logic flush_if_id,
    output logic flush_id_ex,
    // PC redirect control
    output ctrl_pkg::pc_sel_t pc_sel,
    output logic pc_redirect_valid
);
    import ctrl_pkg::*;
    logic accepted_redirect;
    logic mret_selected;
    // =================================================
    // 1. REDIRECT ACCEPTANCE
    // =================================================
    // A redirect is accepted only when EX can advance.
    //
    // If MEM is blocked, EX must retain its instruction.
    // If an iterative M operation is incomplete, EX must
    // retain that operation.
    // If EX operands are unavailable, EX cannot resolve
    // a valid redirect yet.
    //
    // An older MEM trap always takes priority.
    always_comb begin
        accepted_redirect = 1'b0;
        if (!rst &&
            !mem_trap_valid &&
            !mem_block &&
            !md_stall &&
            !ex_operand_stall &&
            (ex_redirect_valid || mret_valid)) begin
            accepted_redirect = 1'b1;
        end
    end
    // =================================================
    // 2. EVENT ARBITRATION
    // =================================================
    event_arbiter u_event_arbiter (
        .rst                    (rst),
        .mem_trap_valid         (mem_trap_valid),
        .ex_redirect_valid      (accepted_redirect),
        .mem_block               (mem_block),
        .md_stall                (md_stall),
        .ex_operand_stall        (ex_operand_stall),
        .decode_hazard           (decode_hazard),
        .selected_event          (selected_event),
        .trap_selected           (trap_selected),
        .ex_redirect_selected   (ex_redirect_selected),
        .mem_block_selected      (mem_block_selected),
        .md_stall_selected       (md_stall_selected),
        .ex_operand_stall_selected(ex_operand_stall_selected),
        .decode_hazard_selected  (decode_hazard_selected),
        .normal_selected         (normal_selected),
        .ex_kill                 (ex_kill)
    );
    // =================================================
    // 3. MRET SELECTION
    // =================================================
    // MRET is treated as an EX redirect event for
    // arbitration, but its PC source is identified
    // separately for redirect control.
    assign mret_selected =
        ex_redirect_selected && mret_valid;
    // =================================================
    // 4. STALL AND HOLD CONTROL
    // =================================================
    stall_hold_logic u_stall_hold_logic (
        .selected_event       (selected_event),
        .trap_selected        (trap_selected),
        .ex_redirect_selected(ex_redirect_selected),
        .pc_enable            (pc_enable),
        .if_id_enable         (if_id_enable),
        .id_ex_hold           (id_ex_hold),
        .ex_mem_hold          (ex_mem_hold),
        .mem_wb_hold          (mem_wb_hold),
        .ex_advance           (ex_advance),
        .mem_advance          (mem_advance)
    );
    // =================================================
    // 5. FLUSH GENERATION
    // =================================================
    flush_gen u_flush_gen (
        .trap_selected          (trap_selected),
        .ex_redirect_selected   (ex_redirect_selected),
        .decode_hazard_selected (decode_hazard_selected),
        .flush_if_id            (flush_if_id),
        .flush_id_ex            (flush_id_ex)
    );
    // =================================================
    // 6. PC REDIRECT CONTROL
    // =================================================
    redirect_ctrl u_redirect_ctrl (
        .trap_selected       (trap_selected),
        .ex_redirect_selected(ex_redirect_selected),
        .mret_selected       (mret_selected),
        .ex_redirect_pc_sel  (ex_redirect_pc_sel),
        .pc_sel              (pc_sel),
        .pc_redirect_valid   (pc_redirect_valid)
    );
endmodule
