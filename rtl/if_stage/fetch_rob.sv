module fetch_rob #(
    parameter int ID_W = 2
)(
    input logic clk,
    input logic rst,
    input logic kill_all,
    // allocation (request handshake)
    input logic alloc_valid,
    input logic [63:0] alloc_pc,
    input logic alloc_pred_taken,
    input logic [63:0] alloc_pred_target,
    output logic full,
    output logic [ID_W-1:0] alloc_id,
    // memory response
    input logic rsp_valid,
    input logic [ID_W-1:0] rsp_id,
    input logic [63:0] rsp_data,
    input logic rsp_error,
    // in-order delivery
    output logic out_valid,
    output logic [63:0] out_pc,
    output logic [31:0] out_inst,
    output logic out_fault,
    output logic out_pred_taken,
    output logic [63:0] out_pred_target,
    input logic out_ready
);
    localparam int DEPTH = 1 << ID_W;

    logic [DEPTH-1:0] used_q, done_q, kill_q, fault_q, pt_q; //Gives the slot status
    logic [63:0] pc_q [DEPTH], ptg_q [DEPTH]; //requested instruction PC. predicted branch target
    logic [31:0] inst_q [DEPTH]; //Returned instruction
    logic [ID_W-1:0] head_q, tail_q;
    logic [ID_W:0] count_q;

    assign full = (count_q == DEPTH);
    assign alloc_id = tail_q;

    // head view: stored result, or the response arriving this very cycle
    logic head_stored, head_bypass, head_ready, head_dead, release_head;
    logic [31:0] rsp_inst;
    assign rsp_inst = pc_q[rsp_id][2] ? rsp_data[63:32] : rsp_data[31:0];
    assign head_stored = used_q[head_q] && done_q[head_q];
    assign head_bypass = used_q[head_q] && !done_q[head_q] && rsp_valid && (rsp_id == head_q);
    assign head_ready = head_stored || head_bypass;
    assign head_dead = kill_q[head_q] || kill_all;

    assign out_valid = head_ready && !head_dead;
    assign out_pc = pc_q[head_q];
    assign out_inst = head_stored ? inst_q[head_q] : rsp_inst;
    assign out_fault = head_stored ? fault_q[head_q] : rsp_error;
    assign out_pred_taken = pt_q[head_q];
    assign out_pred_target = ptg_q[head_q];
    assign release_head = head_ready && (head_dead || out_ready);

    always_ff @(posedge clk) begin
        if (rst) begin
            used_q <= '0;
            done_q <= '0;
            kill_q <= '0;
            fault_q <= '0;
            pt_q <= '0;
            head_q <= '0;
            tail_q <= '0;
            count_q <= '0;
        end else begin
            if (kill_all)
                kill_q <= kill_q | used_q;

            if (rsp_valid) begin
                done_q[rsp_id] <= 1'b1;
                inst_q[rsp_id] <= rsp_inst;
                fault_q[rsp_id] <= rsp_error;
            end

            if (release_head) begin
                used_q[head_q] <= 1'b0;
                done_q[head_q] <= 1'b0;
                kill_q[head_q] <= 1'b0;
                head_q <= head_q + 1'b1;
            end

            if (alloc_valid) begin
                used_q[tail_q] <= 1'b1;
                done_q[tail_q] <= 1'b0;
                kill_q[tail_q] <= 1'b0;   // created in a redirect cycle = new path
                pc_q[tail_q] <= alloc_pc;
                pt_q[tail_q] <= alloc_pred_taken;
                ptg_q[tail_q] <= alloc_pred_target;
                tail_q <= tail_q + 1'b1;
            end
            count_q <= count_q + (alloc_valid ? 1'b1 : 1'b0) - (release_head ? 1'b1 : 1'b0);
        end
    end
endmodule
