// RV64M execution unit, same port contract as the v2.1 unit(My previous version that used excessive stall cycles for MUL/DIV unit, so i modified it into split fast multiplier and radix 4 division with early out).
//   MUL family : 3 cycles in EX (accept, product register, result)
//   DIV family : radix-4 with early-out, 3 .. 35 cycles in EX
module muldiv_unit #(
    parameter int XLEN = 64
)(
    input  logic             clk,
    input  logic             rst,
    input  logic             start,
    input  ctrl_pkg::md_op_t md_op,
    input  logic             word_op,
    input  logic [XLEN-1:0]  operand_a,
    input  logic [XLEN-1:0]  operand_b,
    output logic             busy,
    output logic             done,
    output logic             request_accept,
    output logic [XLEN-1:0]  result
);
    import ctrl_pkg::*;
    logic [XLEN-1:0] operand_a_q, operand_b_q;
    md_op_t          md_op_q;
    logic            word_op_q, mul_run_q, mul_done_q;
    logic            is_mul, div_busy, div_done, div_start;
    logic [XLEN-1:0] mul_res, div_res;

    assign is_mul = (md_op == MD_MUL || md_op == MD_MULH || md_op == MD_MULHSU || md_op == MD_MULHU);
    assign request_accept = start && !mul_run_q && !mul_done_q && !div_busy && !div_done;
    assign div_start      = request_accept && !is_mul;

    always_ff @(posedge clk) begin
        if (rst) begin
            mul_run_q <= 1'b0; mul_done_q <= 1'b0;
            operand_a_q <= '0; operand_b_q <= '0; md_op_q <= MD_NONE; word_op_q <= 1'b0;
        end else begin
            mul_done_q <= mul_run_q;
            mul_run_q  <= request_accept && is_mul;
            if (request_accept) begin
                operand_a_q <= operand_a; operand_b_q <= operand_b;
                md_op_q <= md_op; word_op_q <= word_op;
            end
        end
    end

    mul_pipe #(.XLEN(XLEN)) u_mul_pipe (
        .clk(clk),
        .op(md_op_q),
        .word_op(word_op_q),
        .a(operand_a_q),
        .b(operand_b_q),
        .result(mul_res));

    div_r4 #(.XLEN(XLEN)) u_div_r4 (
        .clk(clk),
        .rst(rst),
        .start(div_start),
        .is_signed(md_op == MD_DIV || md_op == MD_REM),
        .want_rem (md_op == MD_REM || md_op == MD_REMU),
        .word_op(word_op),
        .a(operand_a),
        .b(operand_b),
        .busy(div_busy),
        .done(div_done),
        .result(div_res));

    assign busy   = mul_run_q || div_busy;
    assign done   = mul_done_q || div_done;
    assign result = mul_done_q ? mul_res : div_res;
endmodule
