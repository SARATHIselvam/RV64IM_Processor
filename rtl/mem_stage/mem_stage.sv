//This module is modified from my initial implementation as it used lots of load use stall cycles costing the CPI it prompt me to change the architecture.


// MEM stage: single-cycle loads + post-retire store buffer
//
//  load  fast path : the request leaves in the EX cycle (address straight from the
//                    adder); the data comes back while the load sits in MEM, so a
//                    load costs 0 stall cycles.
//  load  slow path : when the fast path is not safe (store buffer overlap, port
//                    busy) the request is issued from MEM: 1 stall cycle, or the
//                    load is forwarded from / waits for the store buffer.
//  store           : align + range check, then into the store buffer; waits only
//                    when the buffer is full.
//  fence / fence.i : wait for the store buffer to drain.
// D-MEM is a single in-order port; loads have priority over buffer drains.
module mem_stage #(
    parameter int XLEN = 64,
    parameter logic [XLEN-1:0] DMEM_BASE  = 64'h0000_0000_0000_8000,
    parameter int              DMEM_BYTES = 32768,
    parameter int              SB_DEPTH   = 4
)(
    input  logic clk,
    input  logic rst,
    input  pipe_pkg::ex_mem_t ex_mem_in,
    // the instruction leaving EX this cycle (for the fast load path)
    input  pipe_pkg::ex_mem_t ex_cand,
    input  logic              ex_depart,
    output logic              fast_issue,
    output logic mem_wb_valid,
    input  logic mem_wb_ready,
    output pipe_pkg::mem_wb_t mem_wb_out,
    output logic mem_stage_ready,
    output logic dmem_req_valid,
    input  logic dmem_req_ready,
    output logic [XLEN-1:0] dmem_req_addr,
    output logic dmem_req_write,
    output logic [XLEN-1:0] dmem_req_wdata,
    output logic [7:0] dmem_req_strb,
    input  logic dmem_rsp_valid,
    input  logic [XLEN-1:0] dmem_rsp_rdata,
    input  logic dmem_rsp_error
);
    import rv64_pkg::*;
    import ctrl_pkg::*;
    import pipe_pkg::*;

    // ---------------- instruction in MEM ----------------
    logic is_load, is_store, is_memory_op, is_barrier;
    logic align_misaligned;
    exception_t align_exc, pma_exc, mem_exception;
    logic [7:0] req_strb;
    logic [XLEN-1:0] req_wdata;
    assign is_load      = (ex_mem_in.ctrl.mem_op == MEM_LOAD);
    assign is_store     = (ex_mem_in.ctrl.mem_op == MEM_STORE);
    assign is_memory_op = is_load || is_store;
    assign is_barrier   = ex_mem_in.ctrl.is_fence || ex_mem_in.ctrl.is_fence_i;

    lsu_align_check #(.XLEN(XLEN)) u_lsu_align_check (
        .valid(ex_mem_in.valid), .mem_op(ex_mem_in.ctrl.mem_op), .mem_funct3(ex_mem_in.mem_funct3),
        .effective_addr(ex_mem_in.ex_result), .incoming_exc(ex_mem_in.exc),
        .misaligned(align_misaligned), .align_exc(align_exc));
    lsu_pma_check #(.XLEN(XLEN), .BASE(DMEM_BASE), .BYTES(DMEM_BYTES)) u_lsu_pma_check (
        .check_en(ex_mem_in.valid && is_memory_op && !ex_mem_in.exc.valid && !align_exc.valid),
        .is_store(is_store), .addr(ex_mem_in.ex_result), .pma_exc(pma_exc));
    strobe_gen u_strobe_gen (.mem_funct3({1'b0, ex_mem_in.mem_funct3[1:0]}),   // size only: LBU/LHU/LWU use the same lanes as LB/LH/LW
                              .addr_offset(ex_mem_in.ex_result[2:0]), .req_strb(req_strb));
    store_formatter #(.XLEN(XLEN)) u_store_formatter (
        .store_data(ex_mem_in.store_data), .addr_offset(ex_mem_in.ex_result[2:0]),
        .mem_funct3(ex_mem_in.mem_funct3), .req_wdata(req_wdata));

    // ---------------- candidate leaving EX ----------------
    logic cand_is_load; logic [7:0] cand_strb;
    exception_t cand_align_exc, cand_pma_exc; logic cand_misaligned;
    assign cand_is_load = (ex_cand.ctrl.mem_op == MEM_LOAD);
    lsu_align_check #(.XLEN(XLEN)) u_cand_align (
        .valid(ex_cand.valid), .mem_op(ex_cand.ctrl.mem_op), .mem_funct3(ex_cand.mem_funct3),
        .effective_addr(ex_cand.ex_result), .incoming_exc(ex_cand.exc),
        .misaligned(cand_misaligned), .align_exc(cand_align_exc));
    lsu_pma_check #(.XLEN(XLEN), .BASE(DMEM_BASE), .BYTES(DMEM_BYTES)) u_cand_pma (
        .check_en(ex_cand.valid && cand_is_load && !ex_cand.exc.valid && !cand_align_exc.valid),
        .is_store(1'b0), .addr(ex_cand.ex_result), .pma_exc(cand_pma_exc));
    strobe_gen u_cand_strobe (.mem_funct3({1'b0, ex_cand.mem_funct3[1:0]}), .addr_offset(ex_cand.ex_result[2:0]), .req_strb(cand_strb));

    // ---------------- store buffer ----------------
    logic sb_full, sb_empty, sb_alloc, sb_drain_valid, sb_drain_fire, sb_rsp;
    logic [XLEN-1:0] sb_daddr, sb_ddata, sb_fwd_data;
    logic [7:0] sb_dstrb;
    logic q0_overlap, q0_full, q1_overlap, mem_store_overlap;

    store_buffer #(.XLEN(XLEN), .DEPTH(SB_DEPTH)) u_store_buffer (
        .clk(clk), .rst(rst), .alloc(sb_alloc),
        .alloc_addr(ex_mem_in.ex_result), .alloc_data(req_wdata), .alloc_strb(req_strb),
        .full(sb_full), .empty(sb_empty),
        .drain_valid(sb_drain_valid), .drain_addr(sb_daddr), .drain_data(sb_ddata), .drain_strb(sb_dstrb),
        .drain_fire(sb_drain_fire), .drain_rsp(sb_rsp),
        .q0_en(ex_mem_in.valid && is_load), .q0_addr(ex_mem_in.ex_result), .q0_strb(req_strb),
        .q0_overlap(q0_overlap), .q0_full_cover(q0_full), .q0_data(sb_fwd_data),
        .q1_en(ex_cand.valid && cand_is_load), .q1_addr(ex_cand.ex_result), .q1_strb(cand_strb),
        .q1_overlap(q1_overlap));
    // the store now in MEM is not in the buffer yet
    assign mem_store_overlap = ex_mem_in.valid && is_store && !mem_exception.valid &&
                               (ex_mem_in.ex_result[XLEN-1:3] == ex_cand.ex_result[XLEN-1:3]) &&
                               |(req_strb & cand_strb);

    // ---------------- D-MEM port ----------------
    logic slow_issued_q, slow_req, load_issued, rsp_tag_valid, rsp_tag_load, ld_rsp_ok;
    logic mem_early_exc;
    assign mem_early_exc = ex_mem_in.exc.valid || align_exc.valid || pma_exc.valid;
    assign load_issued   = ex_mem_in.mem_txn_started || slow_issued_q;

    assign slow_req   = !rst && ex_mem_in.valid && is_load && !mem_early_exc && !load_issued && !q0_overlap;
    assign fast_issue = !rst && ex_depart && ex_cand.valid && cand_is_load && !ex_cand.exc.valid &&
                        !cand_align_exc.valid && !cand_pma_exc.valid && !q1_overlap &&
                        !mem_store_overlap && dmem_req_ready && !slow_req;
    logic load_req;
    assign load_req       = slow_req || fast_issue;
    assign sb_drain_fire  = sb_drain_valid && !load_req && dmem_req_ready;

    assign dmem_req_valid = load_req || sb_drain_fire;
    assign dmem_req_write = !load_req;
    always_comb begin
        if (slow_req)        dmem_req_addr = {ex_mem_in.ex_result[XLEN-1:3], 3'b000};
        else if (fast_issue) dmem_req_addr = {ex_cand.ex_result[XLEN-1:3], 3'b000};
        else                 dmem_req_addr = {sb_daddr[XLEN-1:3], 3'b000};
    end
    assign dmem_req_wdata = sb_ddata;
    assign dmem_req_strb  = sb_dstrb;

    dmem_rsp_tags u_tags (.clk(clk), .rst(rst), .push(dmem_req_valid && dmem_req_ready), .push_is_load(load_req),
                          .pop(dmem_rsp_valid), .head_valid(rsp_tag_valid), .head_is_load(rsp_tag_load));
    assign ld_rsp_ok = dmem_rsp_valid && rsp_tag_valid && rsp_tag_load;
    assign sb_rsp    = dmem_rsp_valid && rsp_tag_valid && !rsp_tag_load;

    always_ff @(posedge clk) begin
        if (rst) slow_issued_q <= 1'b0;
        else if (slow_req && dmem_req_ready) slow_issued_q <= 1'b1;
        else if (mem_wb_valid && mem_wb_ready && is_load) slow_issued_q <= 1'b0;
    end

    // ---------------- data, exceptions, completion ----------------
    logic [XLEN-1:0] formatted_load_data;
    logic fwd_hit;
    assign fwd_hit = !load_issued && q0_overlap && q0_full;
    load_formatter #(.XLEN(XLEN)) u_load_formatter (
        .mem_rdata(load_issued ? dmem_rsp_rdata : sb_fwd_data),
        .addr_offset(ex_mem_in.ex_result[2:0]), .mem_funct3(ex_mem_in.mem_funct3),
        .load_data(formatted_load_data));

    always_comb begin
        mem_exception = ex_mem_in.exc;
        if (!mem_exception.valid && align_exc.valid) mem_exception = align_exc;
        if (!mem_exception.valid && pma_exc.valid)   mem_exception = pma_exc;
        if (!mem_exception.valid && is_load && load_issued && ld_rsp_ok && dmem_rsp_error) begin
            mem_exception.valid = 1'b1;
            mem_exception.cause = XLEN'(5);
            mem_exception.tval  = ex_mem_in.ex_result;
        end
    end

    logic operation_complete;
    always_comb begin
        if (!ex_mem_in.valid || mem_exception.valid) operation_complete = 1'b1;
        else if (is_load)                            operation_complete = load_issued ? ld_rsp_ok : fwd_hit;
        else if (is_store)                           operation_complete = !sb_full;
        else if (is_barrier)                         operation_complete = sb_empty;
        else                                         operation_complete = 1'b1;
    end

    assign mem_wb_valid    = ex_mem_in.valid && operation_complete;
    assign mem_stage_ready = !ex_mem_in.valid || (operation_complete && mem_wb_ready);
    assign sb_alloc        = mem_wb_valid && mem_wb_ready && is_store && !mem_exception.valid;

    always_comb begin
        mem_wb_out = '0;
        mem_wb_out.valid      = mem_wb_valid;
        mem_wb_out.pc         = ex_mem_in.pc;
        mem_wb_out.inst       = ex_mem_in.inst;
        mem_wb_out.rd         = ex_mem_in.rd;
        mem_wb_out.reg_write  = ex_mem_in.ctrl.reg_write && !mem_exception.valid;
        mem_wb_out.wb_sel     = ex_mem_in.ctrl.wb_sel;
        mem_wb_out.ex_result  = ex_mem_in.ex_result;
        mem_wb_out.pc_plus_4  = ex_mem_in.pc_plus_4;
        mem_wb_out.load_data  = (is_load && !mem_exception.valid && operation_complete) ? formatted_load_data : '0;
        mem_wb_out.csr_addr   = ex_mem_in.csr_addr;
        mem_wb_out.csr_old    = ex_mem_in.csr_old;
        mem_wb_out.csr_new    = ex_mem_in.csr_new;
        mem_wb_out.csr_write_en = ex_mem_in.csr_write_en && !mem_exception.valid;
        mem_wb_out.is_mret    = ex_mem_in.ctrl.is_mret;
        mem_wb_out.mem_txn_started = is_memory_op && mem_wb_valid;
        mem_wb_out.mem_txn_done    = is_memory_op && mem_wb_valid;
        mem_wb_out.mem_txn_error   = is_load && ld_rsp_ok && dmem_rsp_error;
        mem_wb_out.exc        = mem_exception;
    end
endmodule
