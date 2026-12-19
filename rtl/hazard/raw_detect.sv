module raw_detect(
    //younger instructions source registers
    input rv64_pkg::reg_idx_t rs1,
    input rv64_pkg::reg_idx_t rs2,
    //source usage information
    input logic uses_rs1,
    input logic uses_rs2,
    //older instruction destination register
    input rv64_pkg:: reg_idx_t older_rd,
    input logic older_valid,
    input logic older_reg_write,
    //Dependency outputs
    output logic raw_rs1,
    output logic raw_rs2,
    output logic raw_any
    );
    always_comb begin
        raw_rs1 = 1'b0;
        raw_rs2 = 1'b0;
        //Check dependency for source operand 1
        if (older_valid && older_reg_write && uses_rs1 && (rs1 != 5'd0) && (rs1 == older_rd)) begin
            raw_rs1 = 1'b1;
        end
        //check dependency for source operand 2
        if (older_valid && older_reg_write && uses_rs2 && (rs2 != 5'd0) && (rs2 == older_rd)) begin
            raw_rs2 = 1'b1;
        end
        raw_any = raw_rs1 || raw_rs2;
    end
endmodule
