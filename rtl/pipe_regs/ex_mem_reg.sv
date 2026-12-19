module ex_mem_reg (
    input logic clk,
    input logic rst,
    input logic flush,
    input logic hold,
    input pipe_pkg::ex_mem_t ex_mem_in,
    output pipe_pkg::ex_mem_t ex_mem_out
);
    import pipe_pkg::*;
    ex_mem_t ex_mem_q;
    always_ff @(posedge clk) begin
        if (rst) begin
            ex_mem_q <= '0;
        end
        else if (flush) begin
            ex_mem_q <= '0;
        end
        else if (hold) begin
            ex_mem_q <= ex_mem_q;
        end
        else begin
            ex_mem_q <= ex_mem_in;
        end
    end
    assign ex_mem_out = ex_mem_q;
endmodule
