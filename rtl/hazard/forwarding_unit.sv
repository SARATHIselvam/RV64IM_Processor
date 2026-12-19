module forwarding_unit(
    //Source operands from ID/EX
    input rv64_pkg::reg_idx_t rs1,
    input rv64_pkg::reg_idx_t rs2,
    input logic uses_rs1,
    input logic uses_rs2,
    //EX/MEM producer
    input logic ex_mem_valid,
    input logic ex_mem_reg_write,
    input rv64_pkg::reg_idx_t ex_mem_rd,
    input logic ex_mem_result_ready,
    //MEM/WB producer
    input logic mem_wb_valid,
    input logic mem_wb_reg_write,
    input rv64_pkg::reg_idx_t mem_wb_rd,
    input logic mem_wb_result_ready,
    //forwarding selections
    output ctrl_pkg::fwd_sel_t fwdA_sel,
    output ctrl_pkg::fwd_sel_t fwdB_sel,
    //Operand availability
    output logic fwdA_ready,
    output logic fwdB_ready
    );
    import ctrl_pkg::*;
    //Internal dependency matches
    logic ex_mem_match_rs1;
    logic ex_mem_match_rs2;
    logic mem_wb_match_rs1;
    logic mem_wb_match_rs2;
    always_comb begin
        //Default ah it should select from the register files
        fwdA_sel = FWD_RF;
        fwdB_sel = FWD_RF;
        //Default readiness
        fwdA_ready = 1'b1;
        fwdB_ready = 1'b1;
        //Match detection
        ex_mem_match_rs1 = ex_mem_valid && ex_mem_reg_write && (ex_mem_rd != 5'd0) && (rs1 == ex_mem_rd);
        ex_mem_match_rs2 = ex_mem_valid && ex_mem_reg_write && (ex_mem_rd != 5'd0) && (rs2 == ex_mem_rd);
        mem_wb_match_rs1 = mem_wb_valid && mem_wb_reg_write && (mem_wb_rd != 5'd0) && (rs1 == mem_wb_rd);
        mem_wb_match_rs2 = mem_wb_valid && mem_wb_reg_write && (mem_wb_rd != 5'd0) && (rs2 == mem_wb_rd);
        //Forwarding for operand A (rs1)
        if (uses_rs1 && (rs1 != 5'd0))begin
            if(ex_mem_match_rs1) begin
                if (ex_mem_result_ready) begin
                    fwdA_sel = FWD_EX_MEM;
                    fwdA_ready = 1'b1;
                end
                else begin
                    fwdA_ready = 1'b0;
                end
            end
            else if (mem_wb_match_rs1) begin
                if (mem_wb_result_ready) begin
                    fwdA_sel = FWD_MEM_WB;
                    fwdA_ready = 1'b1;
                end
                else begin
                    fwdA_ready = 1'b0;
                end
            end
        end
        //Forwarding for Operand B
        if (uses_rs2 && (rs2 != 5'd0)) begin
            if (ex_mem_match_rs2) begin
                if (ex_mem_result_ready) begin
                    fwdB_sel = FWD_EX_MEM;
                    fwdB_ready = 1'b1;
                end
                else begin
                    fwdB_ready = 1'b0;
                end
            end
            else if (mem_wb_match_rs2) begin
                if (mem_wb_result_ready) begin
                    fwdB_sel = FWD_MEM_WB;
                    fwdB_ready = 1'b1;
                end
                else begin
                    fwdB_ready = 1'b0;
                end
            end
        end
    end
endmodule
