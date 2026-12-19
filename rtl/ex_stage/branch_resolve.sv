// Compares the fetch-time prediction with what EX actually computed.
//   miss      : redirect to miss_target (applies to ANY instruction, so a stale
//               BTB hit on a non-branch is repaired too)
//   bp_up_*   : trains the BTB when a control transfer leaves EX
//   bp_inv_*  : removes a BTB entry that predicted taken for a non-branch
//   ras_*     : updates the committed return-address stack
module branch_resolve
    import bp_pkg::*;
(
    input  pipe_pkg::id_ex_t x,
    input  logic             resolved,     // EX result is final this cycle
    input  logic             depart,       // ... and it moves on this cycle
    input  logic             act_taken,
    input  logic [63:0]      act_target,
    input  logic             ex_exc_valid,
    output logic             miss,
    output logic [63:0]      miss_target,
    output logic             bp_up_valid,
    output logic             bp_up_is_cond,
    output logic             bp_up_taken,
    output logic [63:0]      bp_up_pc,
    output logic [63:0]      bp_up_target,
    output bp_type_t         bp_up_type,
    output logic             bp_inv_valid,
    output logic [63:0]      bp_inv_pc,
    output logic             ras_push,
    output logic [63:0]      ras_addr,
    output logic             ras_pop
);
    import ctrl_pkg::*;
    logic is_cond, is_ctrl, call, ret, clean;

    assign is_cond = (x.ctrl.branch_op != BR_NONE);
    assign is_ctrl = is_cond || x.ctrl.is_jal || x.ctrl.is_jalr;
    assign call    = (x.ctrl.is_jal || x.ctrl.is_jalr) && (x.rd == 5'd1 || x.rd == 5'd5);
    assign ret     = x.ctrl.is_jalr && x.rd == 5'd0 && (x.rs1 == 5'd1 || x.rs1 == 5'd5);
    assign clean   = x.valid && !x.exc.valid && !ex_exc_valid;

    assign miss = resolved && clean &&
                  ((x.pred_taken != act_taken) ||
                   (act_taken && (x.pred_target != act_target)));
    assign miss_target = act_taken ? act_target : x.pc + 64'd4;

    assign bp_up_valid   = depart && clean && is_ctrl;
    assign bp_up_is_cond = is_cond;
    assign bp_up_taken   = act_taken;
    assign bp_up_pc      = x.pc;
    assign bp_up_target  = act_target;
    assign bp_up_type    = ret ? BP_RET : call ? BP_CALL : is_cond ? BP_COND : BP_JUMP;

    assign bp_inv_valid  = depart && clean && x.pred_taken && !is_ctrl;
    assign bp_inv_pc     = x.pc;

    assign ras_push = depart && clean && call;
    assign ras_pop  = depart && clean && ret;
    assign ras_addr = x.pc + 64'd4;
endmodule
