// Prefetch FIFO between the reorder buffer and IF/ID.
// Pass-through when empty (no added latency); decouples fetch from EX stalls.
module fetch_fifo #(
    parameter int W = 162,
    parameter int DEPTH = 4
)(
    input logic clk,
    input logic rst,
    input logic flush,
    input logic in_valid,
    output logic in_ready,
    input logic [W-1:0] in_data,
    output logic out_valid,
    output logic [W-1:0] out_data,
    input logic out_ready
);
    localparam int PW = $clog2(DEPTH);
    logic [W-1:0] mem_q [DEPTH];
    logic [PW-1:0] rd_q, wr_q;
    logic [PW:0] cnt_q;
    logic empty, push, pop;

    assign empty = (cnt_q == 0);
    assign in_ready = (cnt_q != DEPTH);
    assign out_valid = !empty || in_valid;
    assign out_data = empty ? in_data : mem_q[rd_q];
    assign pop = !empty && out_ready;
    assign push = in_valid && in_ready && !(empty && out_ready);

    always_ff @(posedge clk) begin
        if (rst || flush) begin
            rd_q <= '0;
            wr_q <= '0;
            cnt_q <= '0;
        end else begin
            if (push) begin
                mem_q[wr_q] <= in_data;
                wr_q <= wr_q + 1'b1;
            end
            if (pop)
                rd_q <= rd_q + 1'b1;
            cnt_q <= cnt_q + (push ? 1'b1 : 1'b0) - (pop ? 1'b1 : 1'b0);
        end
    end
endmodule
