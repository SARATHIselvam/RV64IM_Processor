// 32-entry direct-mapped branch target buffer, full tags (no aliasing),
// 2-bit saturating direction counters for conditional branches.
module fetch_btb
    import bp_pkg::*;
#(
    parameter int ENTRIES = 32
)(
    input logic clk,
    input logic rst,

    // look up interface
    input logic [63:0] lk_pc, //PC of the instruction currently being fetched
    output logic lk_hit,//Indicates whether the BTB contains a matching PC
    output bp_type_t lk_type,//Stored branch type
    output logic [63:0] lk_target,//Predicted target address
    output logic lk_pred_taken,//Direction prediction

    //Update interface from the Execution stage
    input logic up_valid,//A valid control transfer instruction is resolved
    input logic [63:0] up_pc,//Original PC of that instruction
    input logic up_is_cond,//Whether it is a conditional branch
    input logic up_taken,//Actual branch outcome
    input logic [63:0] up_target,//Actual target address
    input bp_type_t up_type,//Actual branch type

    // remove an entry that predicted taken for a non-branch
    input logic inv_valid,
    input logic [63:0] inv_pc
);
    localparam int IDX_W = $clog2(ENTRIES);
    localparam int TAG_W = 64 - 2 - IDX_W;

    logic [ENTRIES-1:0] valid_q;
    logic [TAG_W-1:0] tag_q [ENTRIES];
    logic [63:0] target_q [ENTRIES];
    bp_type_t type_q [ENTRIES];
    logic [1:0] ctr_q [ENTRIES];

    logic [IDX_W-1:0] lk_idx, up_idx, inv_idx;
    assign lk_idx = lk_pc [2 +: IDX_W];
    assign up_idx = up_pc [2 +: IDX_W];
    assign inv_idx = inv_pc[2 +: IDX_W];

    assign lk_hit = valid_q[lk_idx] && (tag_q[lk_idx] == lk_pc[63 -: TAG_W]);
    assign lk_type = type_q[lk_idx];
    assign lk_target = target_q[lk_idx];
    assign lk_pred_taken = lk_hit && ((type_q[lk_idx] != BP_COND) || ctr_q[lk_idx][1]); //type_q[lk_idx] != BP_COND, because the unconditional jumps are always taken.
    //ctr_q[lk_idx][1] this condition checks the selected entry's 2 bit saturating counter's bit[1] as the MSB of the counter decides the Prediction taken or not taken

    logic up_match;
    assign up_match = valid_q[up_idx] && (tag_q[up_idx] == up_pc[63 -: TAG_W]);

    always_ff @(posedge clk) begin
        if (rst) begin
            valid_q <= '0;
        end else begin
            if (inv_valid && valid_q[inv_idx] && (tag_q[inv_idx] == inv_pc[63 -: TAG_W])) begin
                valid_q[inv_idx] <= 1'b0;
            end
            if (up_valid) begin
                if (up_match) begin
                    if (up_is_cond) begin
                        if (up_taken && ctr_q[up_idx] != 2'b11)
                            ctr_q[up_idx] <= ctr_q[up_idx] + 2'd1;
                        if (!up_taken && ctr_q[up_idx] != 2'b00)
                            ctr_q[up_idx] <= ctr_q[up_idx] - 2'd1;
                    end
                    if (up_taken) begin
                        target_q[up_idx] <= up_target;
                        type_q[up_idx] <= up_type;
                    end
                end
                else if (!up_is_cond || up_taken) begin
                    valid_q[up_idx] <= 1'b1;
                    tag_q[up_idx] <= up_pc[63 -: TAG_W];
                    target_q[up_idx] <= up_target;
                    type_q[up_idx] <= up_type;
                    ctr_q[up_idx] <= up_is_cond ? 2'b10 : 2'b11;
                end
            end
        end
    end
endmodule
