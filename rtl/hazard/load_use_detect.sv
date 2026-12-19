module load_use_detect(
    //Older load instruction
    input logic load_valid,
    input logic load_reg_write,
    input logic load_is_load,
    input rv64_pkg::reg_idx_t load_rd,
    //Younger instruction
    input logic decode_valid,
    input logic uses_rs1,
    input logic uses_rs2,
    input rv64_pkg::reg_idx_t rs1,
    input rv64_pkg::reg_idx_t rs2,
    input logic load_result_ready,
    output logic load_use_hazard
    );
    logic rs1_match;
    logic rs2_match;
    always_comb begin
        rs1_match = 1'b0;
        rs2_match = 1'b0;
        load_use_hazard = 1'b0;
        if (load_valid && load_reg_write && load_is_load && (load_rd != 5'd0) && decode_valid) begin
            rs1_match = uses_rs1 && (rs1 == load_rd);
            rs2_match = uses_rs2 && (rs2 == load_rd);
        end
        //stall only when the required load is unavailable
        if((rs1_match || rs2_match) && !load_result_ready)begin
            load_use_hazard = 1'b1;
        end
    end
endmodule
