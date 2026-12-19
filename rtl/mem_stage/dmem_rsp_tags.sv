// D-MEM answers in order; this queue remembers whether each outstanding
// request was a load (data goes to MEM) or a buffered store (goes to the buffer).
module dmem_rsp_tags #(
    parameter int DEPTH = 4
)(
    input  logic clk,
    input  logic rst,
    input  logic push,
    input  logic push_is_load,
    input  logic pop,
    output logic head_valid,
    output logic head_is_load
);
    localparam int PW = $clog2(DEPTH);
    logic [DEPTH-1:0] tag_q;
    logic [PW-1:0] rd_q, wr_q;
    logic [PW:0] cnt_q;
    assign head_valid   = (cnt_q != 0);
    assign head_is_load = tag_q[rd_q];
    always_ff @(posedge clk) begin
        if (rst) begin rd_q <= '0; wr_q <= '0; cnt_q <= '0; end
        else begin
            if (push) begin tag_q[wr_q] <= push_is_load; wr_q <= wr_q + 1'b1; end
            if (pop)  rd_q <= rd_q + 1'b1;
            cnt_q <= cnt_q + (push ? 1'b1 : 1'b0) - (pop ? 1'b1 : 1'b0);
        end
    end
endmodule
