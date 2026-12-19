module if_id_reg (
    input logic clk,
    input logic rst,
    // Pipeline control
    input logic enable,
    input logic flush,
    // IF stage interface
    input pipe_pkg::if_id_t if_id_in,
    // ID stage interface
    output pipe_pkg::if_id_t if_id_out
);
    import pipe_pkg::*;
    // IF/ID pipeline register
    always_ff @(posedge clk) begin
        if (rst) begin
            if_id_out <= '0;
        end
        // Flush has priority over enable.
        // Inject a bubble into the ID stage.
        else if (flush) begin
            if_id_out <= '0;
        end
        // Hold the current instruction.
        else if (!enable) begin
            if_id_out <= if_id_out;
        end
        // Advance: capture the fetched instruction.
        else begin
            if_id_out <= if_id_in;
        end
    end
endmodule
//Modified this module after witnessing that during flush, it clears only valid and exc while leaving the stale PC and instruction data in the register
//Although valid 0 makes the stale payloach architecturally inactive, my AI partner ChatGPT suggested that clearing the entire pipline entry is cleaner and safer
//ID_STAGE
