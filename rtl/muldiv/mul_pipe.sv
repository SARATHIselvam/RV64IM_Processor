module mul_pipe #(
    parameter int XLEN = 64
)(
    input logic clk,
    input ctrl_pkg::md_op_t op,
    input logic word_op,
    input logic [XLEN-1:0] a,
    input logic [XLEN-1:0] b,
    output logic [XLEN-1:0] result//valid one cycle after a/b are stable
);
    import ctrl_pkg::*;
    logic signed [XLEN:0] sa, sb;
    logic signed [2*XLEN+1:0] prod_d, prod_q;
    md_op_t op_q; logic word_q;

    always_comb begin
        sa = (op == MD_MULH || op == MD_MULHSU) ? {a[XLEN-1], a} : {1'b0, a};
        sb = (op == MD_MULH) ? {b[XLEN-1], b} : {1'b0, b};
        prod_d = sa * sb;
    end
    always_ff @(posedge clk) begin
        prod_q <= prod_d;
        op_q <= op;
        word_q <= word_op;
    end
    always_comb begin
        if (op_q == MD_MUL)
            result = word_q ? {{32{prod_q[31]}}, prod_q[31:0]} : prod_q[XLEN-1:0];
        else
            result = prod_q[2*XLEN-1:XLEN];
    end
endmodule
