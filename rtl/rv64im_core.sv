module rv64im_core #(
    parameter logic [63:0] RESET_PC = 64'h0000_0000_0000_0000,
    parameter int unsigned FETCH_ID_W = 2,
    parameter logic [63:0] DMEM_BASE_ADDR = 64'h0000_0000_0000_8000,
    parameter int unsigned DMEM_BYTES = 32768,
    parameter logic [63:0] MVENDORID_VALUE = 64'd0,
    parameter logic [63:0] MARCHID_VALUE   = 64'd0,
    parameter logic [63:0] MIMPID_VALUE    = 64'd0,
    parameter logic [63:0] MHARTID_VALUE  = 64'd0
)(
    input logic clk,
    input logic rst,
    // =========================================================
    // INSTRUCTION MEMORY INTERFACE
    // =========================================================
    output logic        imem_req_valid,
    input  logic        imem_req_ready,
    output logic [63:0] imem_req_addr,
    output logic [FETCH_ID_W-1:0] imem_req_id,
    input  logic [FETCH_ID_W-1:0] imem_rsp_id,
    input  logic        imem_rsp_valid,
    output logic        imem_rsp_ready,
    input  logic [63:0] imem_rsp_data,
    input  logic        imem_rsp_error,
    // =========================================================
    // DATA MEMORY INTERFACE
    // =========================================================
    output logic        dmem_req_valid,
    input  logic        dmem_req_ready,
    output logic [63:0] dmem_req_addr,
    output logic        dmem_req_write,
    output logic [63:0] dmem_req_wdata,
    output logic [7:0]  dmem_req_strb,
    input  logic        dmem_rsp_valid,
    input  logic [63:0] dmem_rsp_rdata,
    input  logic        dmem_rsp_error,
    // =========================================================
    // INTERRUPT INPUTS
    // =========================================================
    input logic software_irq_pending,
    input logic timer_irq_pending,
    input logic external_irq_pending
);
    import rv64_pkg::*;
    import ctrl_pkg::*;
    import pipe_pkg::*;
    import csr_pkg::*;
    import bp_pkg::*;
    // =========================================================
    // 1. PIPELINE PAYLOADS
    // =========================================================
    if_id_t  if_id_candidate;
    if_id_t  if_id_q;
    id_ex_t  id_ex_candidate;
    id_ex_t  id_ex_q;
    ex_mem_t ex_mem_candidate;
    ex_mem_t ex_mem_q;
    mem_wb_t mem_wb_candidate;
    mem_wb_t mem_wb_q;
    // =========================================================
    // 2. IF STAGE SIGNALS
    // =========================================================
    logic        fetch_valid;
    logic        fetch_ready;
    logic [63:0] fetch_pc;
    logic [31:0] fetch_inst;
    logic        fetch_fault;
    pc_sel_t     if_redirect_pc_sel;
    logic [63:0] if_branch_target;
    logic [63:0] if_jal_target;
    logic [63:0] if_jalr_target;
    logic [63:0] if_trap_target;
    logic [63:0] if_mret_target;
    // =========================================================
    // 3. ID STAGE SIGNALS
    // =========================================================
    logic decode_valid;
    logic decode_uses_rs1;
    logic decode_uses_rs2;
    reg_idx_t decode_rs1;
    reg_idx_t decode_rs2;
    logic decode_csr_enable;
    logic decode_csr_read_enable;
    logic [11:0] decode_csr_addr;
    // =========================================================
    // 4. EX STAGE SIGNALS
    // =========================================================
    logic [11:0] ex_csr_read_addr;
    logic [63:0] ex_csr_read_data;
    logic csr_access_illegal;
    logic ex_advance;
    logic        ex_redirect_valid;
    logic [63:0] ex_redirect_target;
    exception_t ex_exception;
    logic md_stall;
    // =========================================================
    // 5. HAZARD AND FORWARDING SIGNALS
    // =========================================================
    fwd_sel_t fwdA_sel;
    fwd_sel_t fwdB_sel;
    logic fwdA_ready;
    logic fwdB_ready;
    logic operands_ready;
    logic ex_operand_stall;
    logic load_use_hazard;
    logic csr_hazard;
    logic decode_hazard;
    logic ex_mem_result_ready;
    logic mem_wb_result_ready;
    // =========================================================
    // 6. MEM STAGE SIGNALS
    // =========================================================
    logic mem_wb_valid;
    logic mem_wb_ready;
    logic mem_wb_in_ready;
    logic mem_stage_ready;
    logic mem_block;
    // =========================================================
    // 7. WB STAGE SIGNALS
    // =========================================================
    reg_idx_t rf_waddr;
    logic [63:0] rf_wdata;
    logic rf_we;
    logic wb_commit;
    logic retire_valid;
    logic csr_commit_enable;
    // =========================================================
    // 8. PIPELINE CONTROL SIGNALS
    // =========================================================
    pipeline_event_t selected_event;
    logic trap_selected;
    logic ex_redirect_selected;
    logic mem_trap_valid;
    logic mem_block_selected;
    logic md_stall_selected;
    logic ex_operand_stall_selected;
    logic decode_hazard_selected;
    logic normal_selected;
    logic ex_kill;
    logic pc_enable;
    logic if_id_enable;
    logic id_ex_hold;
    logic ex_mem_hold;
    logic mem_wb_hold;
    logic mem_advance;
    logic flush_if_id;
    logic flush_id_ex;
    pc_sel_t ex_redirect_pc_sel;
    pc_sel_t pc_sel;
    logic pc_redirect_valid;
    // =========================================================
    // 9. CSR AND TRAP SIGNALS
    // =========================================================
    logic csr_illegal;
    logic csr_read_illegal;
    logic csr_write_illegal;
    logic [63:0] csr_read_data;
    logic [63:0] mstatus_value;
    logic [63:0] mie_value;
    logic [63:0] mip_value;
    logic [63:0] mtvec_value;
    logic [63:0] mepc_value;
    // CSR access interface
    logic csr_access_valid;
    logic csr_access_read;
    logic csr_access_write;
    // Exception candidates
    logic mem_exc_valid;
    logic ex_exc_valid;
    logic id_exc_valid;
    logic if_exc_valid;
    logic [63:0] mem_exc_pc;
    logic [63:0] ex_exc_pc;
    logic [63:0] id_exc_pc;
    logic [63:0] if_exc_pc;
    cause_t mem_exc_cause;
    cause_t ex_exc_cause;
    cause_t id_exc_cause;
    cause_t if_exc_cause;
    logic [63:0] mem_exc_tval;
    logic [63:0] ex_exc_tval;
    logic [63:0] id_exc_tval;
    logic [63:0] if_exc_tval;
    // Exception arbitration
    logic selected_exc_valid;
    logic [63:0] selected_exc_pc;
    cause_t selected_exc_cause;
    logic [63:0] selected_exc_tval;
    logic mem_exc_selected;
    logic ex_exc_selected;
    logic id_exc_selected;
    logic if_exc_selected;
    logic exc_ready;
    logic exc_accept;
    // Interrupt control
    logic interrupt_boundary;
    logic sync_exception_wins;
    logic [63:0] boundary_pc;
    logic irq_valid;
    logic irq_accept;
    cause_t irq_cause;
    logic [63:0] irq_pc;
    logic mei_pending;
    logic msi_pending;
    logic mti_pending;
    logic irq_ready;
    // Trap control
    logic trap_valid;
    logic trap_accept;
    logic trap_update;
    logic [63:0] trap_pc;
    cause_t trap_cause;
    logic [63:0] trap_tval;
    logic [63:0] trap_target;
    logic trap_redirect;
    // MRET control
    logic mret_valid;
    logic mret_allow;
    logic mret_update;
    logic mret_redirect;
    logic [63:0] mret_target;
    // =========================================================
    // 10. COMMON CONTROL QUALIFICATION
    // =========================================================
    // WB is permanently ready in this integration.
    // Older WB instructions may retire while a younger MEM
    // instruction is being selected for synchronous exception.
    assign wb_commit = 1'b1;
    assign mem_wb_ready = 1'b1;
    // MEM/WB result is available for forwarding when valid.
    assign mem_wb_result_ready = mem_wb_q.valid;
    // EX/MEM ALU, jump-link and CSR results are available.
    // Load results are not available until MEM/WB.
    assign ex_mem_result_ready =
        ex_mem_q.valid &&
        (ex_mem_q.ctrl.wb_sel != WB_MEM_RESULT);
    assign mem_block = !mem_stage_ready;
    assign csr_access_illegal = csr_illegal;
    // =========================================================
    // 11. INSTRUCTION FETCH STAGE
    // =========================================================
    // ---------------- v3.0 front end: multi-fetch + BTB/RAS ----------------
    id_ex_t      id_ex_from_id;                // declared first: Vivado does not allow use-before-declaration
    logic        id_redirect;
    logic [63:0] id_redirect_target;
    logic        fetch_pred_taken;
    logic [63:0] fetch_pred_target;
    logic        bp_up_valid, bp_up_is_cond, bp_up_taken, bp_inv_valid, ras_push, ras_pop, ex_pred_miss;
    logic [63:0] bp_up_pc, bp_up_target, bp_inv_pc, ras_addr, ex_miss_target, fetch_redirect_target;
    bp_type_t    bp_up_type;
    logic        ex_depart, mem_fast_issue;
    ex_mem_t     ex_mem_to_reg;

    always_comb begin
        case (pc_sel)
            PC_TRAP: fetch_redirect_target = trap_target;
            PC_MRET: fetch_redirect_target = mret_target;
            default: fetch_redirect_target = ex_miss_target;
        endcase
    end

    if_stage #(
        .ID_W    (FETCH_ID_W),
        .RESET_PC(RESET_PC)
    ) u_if_stage (
        .clk (clk), .rst (rst),
        .redirect_valid  (pc_redirect_valid || id_redirect),
        .ras_recover     (pc_redirect_valid),
        .redirect_target (pc_redirect_valid ? fetch_redirect_target : id_redirect_target),
        .imem_req_valid (imem_req_valid), .imem_req_ready (imem_req_ready),
        .imem_req_addr (imem_req_addr),   .imem_req_id (imem_req_id),
        .imem_rsp_valid (imem_rsp_valid), .imem_rsp_ready (imem_rsp_ready),
        .imem_rsp_id (imem_rsp_id),       .imem_rsp_data (imem_rsp_data),
        .imem_rsp_error (imem_rsp_error),
        .fetch_valid (fetch_valid), .fetch_ready (fetch_ready),
        .fetch_pc (fetch_pc), .fetch_inst (fetch_inst), .fetch_fault (fetch_fault),
        .fetch_pred_taken (fetch_pred_taken), .fetch_pred_target (fetch_pred_target),
        .bp_up_valid (bp_up_valid), .bp_up_is_cond (bp_up_is_cond), .bp_up_taken (bp_up_taken),
        .bp_up_pc (bp_up_pc), .bp_up_target (bp_up_target), .bp_up_type (bp_up_type),
        .bp_inv_valid (bp_inv_valid), .bp_inv_pc (bp_inv_pc),
        .ras_com_push (ras_push), .ras_com_addr (ras_addr), .ras_com_pop (ras_pop)
    );
    assign fetch_ready = if_id_enable;
    always_comb begin
        if_id_candidate = '0;
        if_id_candidate.valid = fetch_valid;
        if_id_candidate.pc    = fetch_pc;
        if_id_candidate.inst  = fetch_inst;
        if_id_candidate.pred_taken  = fetch_pred_taken;
        if_id_candidate.pred_target = fetch_pred_target;
        if (fetch_valid && fetch_fault) begin
            if_id_candidate.exc.valid = 1'b1;
            if_id_candidate.exc.cause = 64'd1;
            if_id_candidate.exc.tval  = fetch_pc;
        end
    end


if_id_reg u_if_id_reg (
        .clk       (clk),
        .rst       (rst),
        .enable    (if_id_enable),
        .flush     (flush_if_id),
        .if_id_in  (if_id_candidate),
        .if_id_out (if_id_q)
    );
    // =========================================================
    // 13. INSTRUCTION DECODE STAGE
    // =========================================================
    id_stage u_id_stage (
        .clk                    (clk),
        .rst                    (rst),
        .if_id                  (if_id_q),
        // WB-to-ID register-file write and bypass
        .wb_rd_we               (rf_we),
        .wb_rd                  (rf_waddr),
        .wb_rd_data             (rf_wdata),
        // ID/EX candidate
        .id_ex (id_ex_from_id),
        // Hazard metadata
        .decode_valid           (decode_valid),
        .decode_uses_rs1        (decode_uses_rs1),
        .decode_uses_rs2        (decode_uses_rs2),
        .decode_rs1             (decode_rs1),
        .decode_rs2             (decode_rs2),
        // CSR decode metadata
        .decode_csr_enable      (decode_csr_enable),
        .decode_csr_read_enable (decode_csr_read_enable),
        .decode_csr_addr        (decode_csr_addr)
    );
    // =========================================================
    // 14. ID/EX PIPELINE REGISTER
    // =========================================================


    // Decode-stage redirect: JAL and backward conditional branches that the BTB did
    // not predict are redirected here (1 bubble) instead of waiting for EX.
    always_comb begin
        id_redirect_target = if_id_q.pc + id_ex_from_id.imm;
        id_redirect = (selected_event == EVT_NORMAL) && id_ex_from_id.valid && !id_ex_from_id.exc.valid &&
                      !if_id_q.pred_taken && (id_redirect_target[1:0] == 2'b00) &&
                      (id_ex_from_id.ctrl.is_jal ||
                       (id_ex_from_id.ctrl.branch_op != BR_NONE && id_ex_from_id.imm[63]));
        id_ex_candidate = id_ex_from_id;
        id_ex_candidate.pred_taken  = if_id_q.pred_taken  || id_redirect;
        id_ex_candidate.pred_target = id_redirect ? id_redirect_target : if_id_q.pred_target;
    end

    always_comb begin
        ex_mem_to_reg = ex_mem_candidate;
        ex_mem_to_reg.mem_txn_started = mem_fast_issue;    // the load's request already left in EX
    end

    id_ex_reg u_id_ex_reg (
        .clk       (clk),
        .rst       (rst),
        .hold      (id_ex_hold),
        .flush     (flush_id_ex),
        .id_ex_in (id_ex_candidate),
        .wb_we (rf_we),
        .wb_rd (rf_waddr),
        .wb_data (rf_wdata),
        .id_ex_out (id_ex_q)
    );
    // =========================================================
    // 15. HAZARD DETECTION AND FORWARDING
    // =========================================================
    logic core_decode_hazard, mret_hazard;
    function automatic logic wr_mret_csr(input logic we, input logic [11:0] ad);
        return we && (ad == 12'h341 || ad == 12'h300);
    endfunction
    assign mret_hazard = id_ex_candidate.valid && id_ex_candidate.ctrl.is_mret &&   // FIX 3
        ((id_ex_q.valid && wr_mret_csr(id_ex_q.ctrl.csr_write_enable, id_ex_q.csr_addr)) ||
         (ex_mem_q.valid && wr_mret_csr(ex_mem_q.csr_write_en, ex_mem_q.csr_addr)) ||
         (mem_wb_q.valid && wr_mret_csr(mem_wb_q.csr_write_en, mem_wb_q.csr_addr)));
    assign decode_hazard = core_decode_hazard || mret_hazard;
    hazard_unit u_hazard_unit (
        // Decode-stage information
        .decode_valid           (decode_valid),
        .decode_uses_rs1        (decode_uses_rs1),
        .decode_uses_rs2        (decode_uses_rs2),
        .decode_rs1             (decode_rs1),
        .decode_rs2             (decode_rs2),
        // Pipeline entries
        .id_ex                  (id_ex_q),
        .ex_mem                 (ex_mem_q),
        .mem_wb                 (mem_wb_q),
        // Result readiness
        .ex_mem_result_ready    (ex_mem_result_ready),
        .mem_wb_result_ready    (mem_wb_result_ready),
        // EX load results are not bypassed.
        .load_result_ready      (1'b0),
        // CSR decode metadata
        .decode_csr_enable      (decode_csr_enable),
        .decode_csr_read_enable (decode_csr_read_enable),
        .decode_csr_addr        (decode_csr_addr),
        // Forwarding selection
        .fwdA_sel               (fwdA_sel),
        .fwdB_sel               (fwdB_sel),
        // Operand readiness
        .fwdA_ready             (fwdA_ready),
        .fwdB_ready             (fwdB_ready),
        .operands_ready         (operands_ready),
        .ex_operand_stall       (ex_operand_stall),
        // Hazard status
        .load_use_hazard        (load_use_hazard),
        .csr_hazard             (csr_hazard),
        .decode_hazard (core_decode_hazard)
    );
    // =========================================================
    // 16. EXECUTE STAGE
    // =========================================================
    ex_stage #(
        .XLEN(64)
    ) u_ex_stage (
        .clk                (clk),
        .rst                (rst),
        .id_ex_in           (id_ex_q),
        // Older-stage kill
        .ex_kill            (ex_kill),
        // Forwarding sources
        .ex_mem_forward     (ex_mem_q),
        .mem_wb_forward     (mem_wb_q),
        .fwd_sel_rs1        (fwdA_sel),
        .fwd_sel_rs2        (fwdB_sel),
        // Operand readiness
        .operands_ready     (operands_ready),
        // CSR read
        .csr_read_addr      (ex_csr_read_addr),
        .csr_read_data      (ex_csr_read_data),
        // CSR legality
        .csr_access_illegal (csr_access_illegal),
        // EX/MEM advancement
        .ex_advance         (ex_advance),
        // EX/MEM candidate
        .ex_mem_out         (ex_mem_candidate),
        // Redirect request
        .redirect_valid     (ex_redirect_valid),
        .redirect_target    (ex_redirect_target),
        // Exception
        .exc_out            (ex_exception),
        // M-extension
        .md_stall           (md_stall)
    );
    // =========================================================
    // 17. EX/MEM PIPELINE REGISTER
    // =========================================================
    ex_mem_reg u_ex_mem_reg (
        .clk        (clk),
        .rst        (rst),
        // EX kill suppresses younger EX candidates.
        // MEM backpressure holds the current EX/MEM entry.
        .flush      (1'b0),
        .hold       (ex_mem_hold),
        .ex_mem_in  (ex_mem_to_reg),
        .ex_mem_out (ex_mem_q)
    );
    // =========================================================
    // 18. MEMORY STAGE
    // =========================================================
    mem_stage #(.XLEN(64), .DMEM_BASE(DMEM_BASE_ADDR), .DMEM_BYTES(DMEM_BYTES)) u_mem_stage (
        .clk                (clk),
        .rst                (rst),
        .ex_mem_in          (ex_mem_q),
        .ex_cand            (ex_mem_candidate),
        .ex_depart          (ex_depart),
        .fast_issue         (mem_fast_issue),
        // MEM/WB handshake
        .mem_wb_valid       (mem_wb_valid),
        .mem_wb_ready       (mem_wb_ready),
        .mem_wb_out         (mem_wb_candidate),
        // Upstream readiness
        .mem_stage_ready    (mem_stage_ready),
        // Data-memory request
        .dmem_req_valid     (dmem_req_valid),
        .dmem_req_ready     (dmem_req_ready),
        .dmem_req_addr      (dmem_req_addr),
        .dmem_req_write     (dmem_req_write),
        .dmem_req_wdata     (dmem_req_wdata),
        .dmem_req_strb      (dmem_req_strb),
        // Data-memory response
        .dmem_rsp_valid     (dmem_rsp_valid),
        .dmem_rsp_rdata     (dmem_rsp_rdata),
        .dmem_rsp_error     (dmem_rsp_error)
    );
    // =========================================================
    // 19. MEM/WB PIPELINE REGISTER
    // =========================================================
    // A faulting MEM instruction must not enter WB as a
    // normal instruction. Its exception is handled by the
    // trap subsystem.
    //
    // The older instruction already in MEM/WB may still
    // commit during this cycle.
    mem_wb_reg u_mem_wb_reg (
        .clk              (clk),
        .rst              (rst),
        .flush            (1'b0),
        .mem_wb_in_valid  (
            mem_wb_valid &&
            !mem_wb_candidate.exc.valid
        ),
        .mem_wb_in        (mem_wb_candidate),
        .mem_wb_in_ready  (mem_wb_in_ready),
        .mem_wb_out       (mem_wb_q),
        .wb_ready         (mem_wb_ready)
    );
    // =========================================================
    // 20. WRITEBACK STAGE
    // =========================================================
    wb_stage #(
        .XLEN(64)
    ) u_wb_stage (
        .mem_wb_in        (mem_wb_q),
        .wb_commit        (wb_commit),
        .rf_waddr         (rf_waddr),
        .rf_wdata         (rf_wdata),
        .rf_we            (rf_we),
        .retire_valid     (retire_valid)
    );
    // =========================================================
    // 21. CSR ACCESS GENERATION
    // =========================================================
    assign csr_access_valid =
        id_ex_q.valid &&
        id_ex_q.ctrl.csr_enable;
    assign csr_access_read =
        id_ex_q.ctrl.csr_read_enable;
    assign csr_access_write =
        id_ex_q.ctrl.csr_write_enable;
    // CSR state is updated only when the CSR instruction
    // successfully retires from WB.
    assign csr_commit_enable =
        retire_valid &&
        mem_wb_q.csr_write_en &&
        !mem_wb_q.exc.valid;
    // =========================================================
    // 22. EXCEPTION CANDIDATES
    // =========================================================
    // ---------------------------------------------------------
    // MEM exception
    // ---------------------------------------------------------
    assign mem_exc_valid =
        mem_wb_valid &&
        mem_wb_candidate.exc.valid;
    assign mem_exc_pc    = mem_wb_candidate.pc;
    assign mem_exc_cause = cause_t'(mem_wb_candidate.exc.cause);
    assign mem_exc_tval  = mem_wb_candidate.exc.tval;
    // ---------------------------------------------------------
    // EX exception
    // ---------------------------------------------------------
    assign ex_exc_valid =
        id_ex_q.valid &&
        ex_exception.valid;
    assign ex_exc_pc    = id_ex_q.pc;
    assign ex_exc_cause = cause_t'(ex_exception.cause);
    assign ex_exc_tval  = ex_exception.tval;
    // ---------------------------------------------------------
    // ID exception
    // ---------------------------------------------------------
    assign id_exc_valid =
        id_ex_candidate.valid &&
        id_ex_candidate.exc.valid;
    assign id_exc_pc    = id_ex_candidate.pc;
    assign id_exc_cause = cause_t'(id_ex_candidate.exc.cause);
    assign id_exc_tval  = id_ex_candidate.exc.tval;
    // ---------------------------------------------------------
    // IF exception
    // ---------------------------------------------------------
    assign if_exc_valid =
        fetch_valid &&
        fetch_fault;
    assign if_exc_pc    = fetch_pc;
    assign if_exc_cause = cause_t'(64'd1);
    assign if_exc_tval  = fetch_pc;
    // =========================================================
    // 23. MRET QUALIFICATION
    // =========================================================
    assign mret_valid =
        id_ex_q.valid &&
        id_ex_q.ctrl.is_mret &&
        !id_ex_q.exc.valid &&
        !ex_kill;
    // MRET is accepted through EX redirect arbitration.
    assign mret_allow = ex_redirect_selected;
    // =========================================================
    // 24. INTERRUPT BOUNDARY
    // =========================================================
    // Interrupt delivery remains disabled until the core
    // implements a retirement-qualified interrupt boundary
    // and guarantees precise handling of younger instructions.
    assign interrupt_boundary = 1'b0;
    assign sync_exception_wins = selected_exc_valid;
    assign boundary_pc = mem_wb_q.pc + 64'd4;
    // =========================================================
    // 25. CSR AND TRAP SUBSYSTEM
    // =========================================================
    csr_trap_top #(
        .MVENDORID_VALUE (MVENDORID_VALUE),
        .MARCHID_VALUE   (MARCHID_VALUE),
        .MIMPID_VALUE    (MIMPID_VALUE),
        .MHARTID_VALUE   (MHARTID_VALUE)
    ) u_csr_trap_top (
        .clk                    (clk),
        .rst                    (rst),
        // EX CSR access legality
        .csr_access_valid       (csr_access_valid),
        .csr_access_read        (csr_access_read),
        .csr_access_write       (csr_access_write),
        .csr_access_addr        (id_ex_q.csr_addr),
        .csr_illegal            (csr_illegal),
        .csr_read_illegal       (csr_read_illegal),
        .csr_write_illegal      (csr_write_illegal),
        // EX CSR read
        .csr_read_enable        (id_ex_q.ctrl.csr_read_enable),
        .csr_read_addr          (ex_csr_read_addr),
        .csr_read_data          (csr_read_data),
        // WB CSR commit
        .csr_commit_enable      (csr_commit_enable),
        .csr_commit_addr        (mem_wb_q.csr_addr),
        .csr_commit_data        (mem_wb_q.csr_new),
        // Machine-mode-only privilege
        .current_privilege      (2'b11),
        // Retirement
        .retire_valid           (retire_valid),
        // MEM exception
        .mem_exc_valid          (mem_exc_valid),
        .mem_exc_pc             (mem_exc_pc),
        .mem_exc_cause          (mem_exc_cause),
        .mem_exc_tval           (mem_exc_tval),
        // EX exception
        .ex_exc_valid           (ex_exc_valid),
        .ex_exc_pc              (ex_exc_pc),
        .ex_exc_cause           (ex_exc_cause),
        .ex_exc_tval            (ex_exc_tval),
        // ID exception
        .id_exc_valid           (id_exc_valid),
        .id_exc_pc              (id_exc_pc),
        .id_exc_cause           (id_exc_cause),
        .id_exc_tval            (id_exc_tval),
        // IF exception
        .if_exc_valid           (if_exc_valid),
        .if_exc_pc              (if_exc_pc),
        .if_exc_cause           (if_exc_cause),
        .if_exc_tval            (if_exc_tval),
        // Selected exception
        .selected_exc_valid     (selected_exc_valid),
        .selected_exc_pc        (selected_exc_pc),
        .selected_exc_cause     (selected_exc_cause),
        .selected_exc_tval      (selected_exc_tval),
        .mem_exc_selected       (mem_exc_selected),
        .ex_exc_selected        (ex_exc_selected),
        .id_exc_selected       (id_exc_selected),
        .if_exc_selected        (if_exc_selected),
        .exc_ready              (exc_ready),
        .exc_accept             (exc_accept),
        // Interrupt inputs
        .software_irq_pending   (software_irq_pending),
        .timer_irq_pending      (timer_irq_pending),
        .external_irq_pending   (external_irq_pending),
        .interrupt_boundary     (interrupt_boundary),
        .sync_exception_wins    (sync_exception_wins),
        .boundary_pc            (boundary_pc),
        // Interrupt outputs
        .irq_valid              (irq_valid),
        .irq_accept             (irq_accept),
        .irq_cause              (irq_cause),
        .irq_pc                 (irq_pc),
        .mei_pending            (mei_pending),
        .msi_pending            (msi_pending),
        .mti_pending            (mti_pending),
        // Trap acceptance
        .trap_allow             (trap_selected),
        .irq_ready              (irq_ready),
        .trap_valid             (trap_valid),
        .trap_accept            (trap_accept),
        .trap_update            (trap_update),
        .trap_pc                (trap_pc),
        .trap_cause             (trap_cause),
        .trap_tval              (trap_tval),
        .trap_target            (trap_target),
        .trap_redirect          (trap_redirect),
        // MRET
        .mret_valid             (mret_valid),
        .mret_allow             (mret_allow),
        .mret_update            (mret_update),
        .mret_redirect          (mret_redirect),
        .mret_target            (mret_target),
        // CSR state visibility
        .mstatus_value          (mstatus_value),
        .mie_value              (mie_value),
        .mip_value              (mip_value),
        .mtvec_value            (mtvec_value),
        .mepc_value             (mepc_value)
    );
    // CSR read data returned to EX.
    assign ex_csr_read_data = (ex_csr_read_addr == 12'hB02 || ex_csr_read_addr == 12'hC02)   // FIX 5
        ? csr_read_data + 64'(mem_wb_q.valid) + 64'(ex_mem_q.valid) : csr_read_data;
    // MEM-stage synchronous exception is the trap event
    // presented to pipeline arbitration.
    assign mem_trap_valid = mem_exc_valid;
    // =========================================================
    // 26. EX REDIRECT TYPE
    // =========================================================
    always_comb begin
        ex_redirect_pc_sel = PC_BRANCH;
        if (id_ex_q.ctrl.is_jalr)
            ex_redirect_pc_sel = PC_JALR;
        else if (id_ex_q.ctrl.is_jal)
            ex_redirect_pc_sel = PC_JAL;
    end
    // =========================================================
    // 27. PIPELINE CONTROL
    // =========================================================
    assign ex_depart = ex_mem_candidate.valid && !ex_mem_hold;
    branch_resolve u_branch_resolve (
        .x (id_ex_q), .resolved (ex_mem_candidate.valid), .depart (ex_depart),
        .act_taken (ex_redirect_valid), .act_target (ex_redirect_target),
        .ex_exc_valid (ex_exception.valid),
        .miss (ex_pred_miss), .miss_target (ex_miss_target),
        .bp_up_valid (bp_up_valid), .bp_up_is_cond (bp_up_is_cond), .bp_up_taken (bp_up_taken),
        .bp_up_pc (bp_up_pc), .bp_up_target (bp_up_target), .bp_up_type (bp_up_type),
        .bp_inv_valid (bp_inv_valid), .bp_inv_pc (bp_inv_pc),
        .ras_push (ras_push), .ras_addr (ras_addr), .ras_pop (ras_pop));

    pipeline_ctrl u_pipeline_ctrl (
        .rst                    (rst),
        // Architectural events
        .mem_trap_valid         (mem_trap_valid),
        .ex_redirect_valid (ex_pred_miss),
        .mret_valid             (mret_valid),
        .ex_redirect_pc_sel     (ex_redirect_pc_sel),
        // Stall requests
        .mem_block              (mem_block),
        .md_stall               (md_stall),
        .ex_operand_stall       (ex_operand_stall),
        .decode_hazard          (decode_hazard),
        // Event arbitration
        .selected_event         (selected_event),
        .trap_selected          (trap_selected),
        .ex_redirect_selected   (ex_redirect_selected),
        .mem_block_selected     (mem_block_selected),
        .md_stall_selected     (md_stall_selected),
        .ex_operand_stall_selected(ex_operand_stall_selected),
        .decode_hazard_selected (decode_hazard_selected),
        .normal_selected        (normal_selected),
        .ex_kill                (ex_kill),
        // Pipeline holds/enables
        .pc_enable              (pc_enable),
        .if_id_enable           (if_id_enable),
        .id_ex_hold             (id_ex_hold),
        .ex_mem_hold            (ex_mem_hold),
        .mem_wb_hold            (mem_wb_hold),
        // Advancement
        .ex_advance             (ex_advance),
        .mem_advance            (mem_advance),
        // Flushes
        .flush_if_id            (flush_if_id),
        .flush_id_ex            (flush_id_ex),
        // PC redirect
        .pc_sel                 (pc_sel),
        .pc_redirect_valid      (pc_redirect_valid)
    );
    // =========================================================
    // 28. FETCH REDIRECT CONNECTIONS
    // =========================================================

endmodule
