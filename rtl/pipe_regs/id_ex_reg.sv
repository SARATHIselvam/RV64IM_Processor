module id_ex_reg(
    input logic clk,
    input logic rst,
    //pipeline control
    input logic hold,
    input logic flush,
    //ID stage interface
    input pipe_pkg::id_ex_t id_ex_in,
    input logic wb_we,
    input logic [4:0] wb_rd,
    input logic [63:0] wb_data,
    //EX stage interface
    output pipe_pkg::id_ex_t id_ex_out
    );
    import pipe_pkg::*;
    //Internal registered pipeline payload
    id_ex_t id_ex_q;
    //ID/EX pipeline register
    always_ff @(posedge clk) begin
        if(rst) begin
            id_ex_q <= '0;
        end
        //Flush: inject a bubble into the EX stage
        else if(flush) begin
            id_ex_q <= '0;
        end
        //Hold: preserve the current pipeline entry
        else if(hold) begin
            id_ex_q <= id_ex_q;
            if (wb_we && wb_rd != 5'd0 && wb_rd == id_ex_q.rs1) id_ex_q.rs1_val <= wb_data;  // FIX 2
            if (wb_we && wb_rd != 5'd0 && wb_rd == id_ex_q.rs2) id_ex_q.rs2_val <= wb_data;  // FIX 2
        end
        //Advance: capture the ID-stage payload
        else begin
            id_ex_q <= id_ex_in;
        end
    end
    assign id_ex_out = id_ex_q;
endmodule
