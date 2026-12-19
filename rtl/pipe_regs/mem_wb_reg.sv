module mem_wb_reg (
    input logic clk,
    input logic rst,
    // Flush control
    input logic flush,
    // MEM stage input
    input logic mem_wb_in_valid,
    input pipe_pkg::mem_wb_t mem_wb_in,
    output logic mem_wb_in_ready,
    // WB stage output
    output pipe_pkg::mem_wb_t mem_wb_out,
    input logic wb_ready
);
    import pipe_pkg::*;
    logic accept;
    //Input readiness
    assign mem_wb_in_ready = !mem_wb_out.valid || wb_ready;
    // An instruction is accepted only when:
    // 1. MEM/WB can accept a new instruction.
    // 2. MEM presents a valid instruction.
    // 3. No flush is active.
    assign accept = mem_wb_in_valid && mem_wb_in_ready && !flush;
    always_ff @(posedge clk) begin
        if (rst) begin
            mem_wb_out <= '0;
        end
        else if (flush) begin
            mem_wb_out <= '0;
        end
        else if (mem_wb_in_ready) begin
            if (mem_wb_in_valid) begin
                // Accept a new instruction from MEM.
                mem_wb_out <= mem_wb_in;
                mem_wb_out.valid <= 1'b1;
            end
            else begin
                // No replacement instruction.
                // Mark the register as empty.
                mem_wb_out <= '0;
            end
        end
        // Otherwise retain the current WB instruction.
    end
endmodule
//changed the module over the conflict of readiness between the mem_stage and the pipeline register
