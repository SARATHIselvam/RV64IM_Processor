// Radix-4 (two quotient bits per cycle) restoring divider with early-out.
// PREP computes magnitudes and skips the leading zeros of the dividend, so
// small dividends finish in a few cycles. Divide-by-zero is resolved in PREP.
module div_r4 #(
    parameter int XLEN = 64
)(
    input logic clk,
    input logic rst,
    input logic start,
    input logic is_signed,
    input logic want_rem,
    input logic word_op,
    input logic [XLEN-1:0] a,
    input logic [XLEN-1:0] b,
    output logic busy,
    output logic done,
    output logic [XLEN-1:0] result
);
    typedef enum logic [1:0] {IDLE, PREP, RUN, DONE} state_t;
    state_t state_q;

    logic [XLEN-1:0] a_q, b_q;
    logic sgn_q, rem_q, word_q;
    logic [XLEN:0] remd_q;// partial remainder
    logic [XLEN-1:0] quo_q, dvs_q;
    logic [5:0] cnt_q;
    logic qneg_q, rneg_q, div0_q;

    //operand conditioning
    logic [XLEN-1:0] a_w, b_w, mag_a, mag_b;
    logic neg_a, neg_b;
    logic [6:0]clz;
    logic [6:0]sh;
    always_comb begin
        a_w = word_q ? (sgn_q ? {{32{a_q[31]}}, a_q[31:0]} : {32'd0, a_q[31:0]}) : a_q;
        b_w = word_q ? (sgn_q ? {{32{b_q[31]}}, b_q[31:0]} : {32'd0, b_q[31:0]}) : b_q;
        neg_a = sgn_q && a_w[XLEN-1];
        neg_b = sgn_q && b_w[XLEN-1];
        mag_a = neg_a ? (~a_w + 1'b1) : a_w;
        mag_b = neg_b ? (~b_w + 1'b1) : b_w;
        clz = 7'd64;
        for (int i = 0; i < XLEN; i++)
            if (mag_a[i]) begin
                clz = 7'(XLEN - 1 - i);
            end
        sh = clz & 7'h7E;// skip an even number of zeros
    end

    //two restoring steps per cycle
    function automatic logic [2*XLEN:0]step2 (input logic [XLEN:0] r, input logic [XLEN-1:0] q, input logic [XLEN-1:0] d);
        logic [XLEN+1:0] s1, s2;
        logic [XLEN:0] r1, r2;
        logic [XLEN-1:0] q1, q2;

        s1 = {r, q[XLEN-1]};

        if (s1 >= {2'b00, d}) begin
            r1 = (s1 - {2'b00, d});
            q1 = {q[XLEN-2:0], 1'b1};
        end
        else begin
            r1 = s1[XLEN:0];
            q1 = {q[XLEN-2:0], 1'b0};
        end
        s2 = {r1, q1[XLEN-1]};
        if (s2 >= {2'b00, d}) begin
            r2 = (s2 - {2'b00, d});
            q2 = {q1[XLEN-2:0], 1'b1};
        end
        else begin
            r2 = s2[XLEN:0];
            q2 = {q1[XLEN-2:0], 1'b0};
        end
        return {r2, q2};
    endfunction


    logic [2*XLEN:0] st;
    assign st = step2(remd_q, quo_q, dvs_q);

    always_ff @(posedge clk) begin
        if (rst) begin
            state_q <= IDLE;
        end else begin
            case (state_q)
                IDLE: if (start) begin
                    a_q <= a;
                    b_q <= b;
                    sgn_q <= is_signed;
                    rem_q <= want_rem;
                    word_q <= word_op;
                    state_q <= PREP;
                end
                PREP: begin
                    div0_q <= (b_w == '0);
                    qneg_q <= neg_a ^ neg_b;
                    rneg_q <= neg_a;
                    remd_q <= '0;
                    dvs_q <= mag_b;
                    quo_q <= (mag_a == '0) ? '0 : (mag_a << sh);
                    cnt_q <= 6'((XLEN - sh) >> 1);
                    state_q <= (b_w == '0 || mag_a == '0) ? DONE : RUN;
                end
                RUN: begin
                    remd_q <= st[2*XLEN:XLEN];
                    quo_q <= st[XLEN-1:0];
                    cnt_q <= cnt_q - 6'd1;
                    if (cnt_q == 6'd1) state_q <= DONE;
                end
                DONE: state_q <= IDLE;
                default: state_q <= IDLE;
            endcase
        end
    end

    assign busy = (state_q == PREP) || (state_q == RUN);
    assign done = (state_q == DONE);

    logic [XLEN-1:0] q_s, r_s, val;
    always_comb begin
        q_s = qneg_q ? (~quo_q + 1'b1) : quo_q;
        r_s = rneg_q ? (~remd_q[XLEN-1:0] + 1'b1) : remd_q[XLEN-1:0];

        if (div0_q)
            val = rem_q ? (word_q ? {{32{a_q[31]}}, a_q[31:0]} : a_q) : '1;

        else val = rem_q ? r_s : q_s;

        result = word_q ? {{32{val[31]}}, val[31:0]} : val;

    end
endmodule
