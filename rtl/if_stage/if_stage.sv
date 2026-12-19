module if_stage
    import bp_pkg::*;
#(
    parameter int ID_W    = 2,
    parameter int FIFO_D  = 4,
    parameter logic [63:0] RESET_PC = 64'h0
)(
    input  logic            clk,
    input  logic            rst,
    // redirect from the central controller (trap, MRET, EX mispredict)
    input  logic            redirect_valid,      // any redirect: flush and refetch
    input  logic            ras_recover,         // only EX/trap/MRET redirects restore the RAS
    input  logic [63:0]     redirect_target,
    // tagged instruction memory port
    output logic            imem_req_valid,
    input  logic            imem_req_ready,
    output logic [63:0]     imem_req_addr,
    output logic [ID_W-1:0] imem_req_id,
    input  logic            imem_rsp_valid,
    output logic            imem_rsp_ready,
    input  logic [ID_W-1:0] imem_rsp_id,
    input  logic [63:0]     imem_rsp_data,
    input  logic            imem_rsp_error,
    // toward IF/ID
    output logic            fetch_valid,
    input  logic            fetch_ready,
    output logic [63:0]     fetch_pc,
    output logic [31:0]     fetch_inst,
    output logic            fetch_fault,
    output logic            fetch_pred_taken,
    output logic [63:0]     fetch_pred_target,
    // predictor training from EX
    input  logic            bp_up_valid,
    input  logic            bp_up_is_cond,
    input  logic            bp_up_taken,
    input  logic [63:0]     bp_up_pc,
    input  logic [63:0]     bp_up_target,
    input  bp_type_t        bp_up_type,
    input  logic            bp_inv_valid,
    input  logic [63:0]     bp_inv_pc,
    input  logic            ras_com_push,
    input  logic [63:0]     ras_com_addr,
    input  logic            ras_com_pop
);
    logic [63:0] pc_q, eff_pc;
    assign eff_pc = redirect_valid ? redirect_target : pc_q;   // refetch starts in the redirect cycle

    // ---- prediction for the PC being requested ----
    logic        btb_hit, btb_taken;
    bp_type_t    btb_type;
    logic [63:0] btb_target, ras_top;
    logic        ras_valid, pred_taken, req_fire;
    logic [63:0] pred_target;

    fetch_btb u_btb (
        .clk(clk),
        .rst(rst),
        .lk_pc(eff_pc),
        .lk_hit(btb_hit),
        .lk_type(btb_type),
        .lk_target(btb_target),
        .lk_pred_taken(btb_taken),
        .up_valid(bp_up_valid),
        .up_pc(bp_up_pc),
        .up_is_cond(bp_up_is_cond),
        .up_taken(bp_up_taken),
        .up_target(bp_up_target),
        .up_type(bp_up_type),
        .inv_valid(bp_inv_valid),
        .inv_pc(bp_inv_pc)
    );

    fetch_ras u_ras (
        .clk(clk),
        .rst(rst),
        .spec_push(req_fire && pred_taken && btb_type == BP_CALL),
        .spec_push_addr(eff_pc + 64'd4),
        .spec_pop (req_fire && pred_taken && btb_type == BP_RET && ras_valid),
        .spec_valid(ras_valid),
        .spec_top(ras_top),
        .com_push(ras_com_push),
        .com_push_addr(ras_com_addr),
        .com_pop(ras_com_pop),
        .recover(ras_recover)
    );

    assign pred_taken  = btb_taken;
    assign pred_target = (btb_type == BP_RET && ras_valid) ? ras_top : btb_target;

    //request side
    logic rob_full;
    logic [ID_W-1:0] rob_alloc_id;
    assign imem_req_valid = !rst && !rob_full;
    assign imem_req_addr = eff_pc;
    assign imem_req_id = rob_alloc_id;
    assign req_fire = imem_req_valid && imem_req_ready;
    assign imem_rsp_ready = 1'b1;// the slot was reserved at request time

    always_ff @(posedge clk) begin
        if (rst)
            pc_q <= RESET_PC;
        else if (req_fire)
            pc_q <= pred_taken ? pred_target : eff_pc + 64'd4;
        else if (redirect_valid)
            pc_q <= redirect_target;
    end

    // in-order response side
    logic rob_out_valid, rob_out_fault, rob_out_pt, fifo_in_ready;
    logic [63:0] rob_out_pc, rob_out_ptg;
    logic [31:0] rob_out_inst;

    fetch_rob #(.ID_W(ID_W)) u_rob (
        .clk(clk),
        .rst(rst),
        .kill_all(redirect_valid),
        .alloc_valid(req_fire),
        .alloc_pc(eff_pc),
        .alloc_pred_taken(pred_taken),
        .alloc_pred_target(pred_target),
        .full(rob_full),
        .alloc_id(rob_alloc_id),
        .rsp_valid(imem_rsp_valid),
        .rsp_id(imem_rsp_id),
        .rsp_data(imem_rsp_data),
        .rsp_error(imem_rsp_error),
        .out_valid(rob_out_valid),
        .out_pc(rob_out_pc),
        .out_inst(rob_out_inst),
        .out_fault(rob_out_fault),
        .out_pred_taken(rob_out_pt),
        .out_pred_target(rob_out_ptg),
        .out_ready(fifo_in_ready)
    );

    // ---- prefetch FIFO ----
    logic fifo_out_valid;
    logic [161:0] fifo_out;
    fetch_fifo #(.W(162), .DEPTH(FIFO_D)) u_fifo (
        .clk(clk),
        .rst(rst),
        .flush(redirect_valid),
        .in_valid(rob_out_valid && !redirect_valid),
        .in_ready(fifo_in_ready),
        .in_data({rob_out_pc, rob_out_inst, rob_out_fault, rob_out_pt, rob_out_ptg}),
        .out_valid(fifo_out_valid),
        .out_data(fifo_out),
        .out_ready(fetch_ready)
    );

    assign fetch_valid = fifo_out_valid && !redirect_valid;
    assign fetch_pc = fifo_out[161:98];
    assign fetch_inst = fifo_out[97:66];
    assign fetch_fault = fifo_out[65];
    assign fetch_pred_taken = fifo_out[64];
    assign fetch_pred_target = fifo_out[63:0];
endmodule
