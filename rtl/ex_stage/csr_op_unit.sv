module csr_op_unit #(
    parameter int XLEN = 64
)(
    //Instruction qualification
    input logic instr_valid,
    input logic exception_valid,
    //CSR read data from CSR register file
    input logic [XLEN-1:0] csr_old,
    //Forwarded RS1 value from the EX forwarding path
    input logic [XLEN-1:0] rs1_data,
    input  rv64_pkg::reg_idx_t rs1_idx,
    //CSR operation controls
    input ctrl_pkg::csr_op_t csr_op,
    input logic csr_use_imm,
    input logic csr_read_enable,
    input logic csr_write_enable,
    //Results carried into EX/MEM
    output logic [XLEN-1:0] csr_old_value,
    output logic [XLEN-1:0] csr_new_value,
    output logic csr_write_en
    );
    import rv64_pkg::*;
    import ctrl_pkg::*;
    logic [XLEN-1:0] csr_source;
    logic csr_source_zero_present;
    //CSR source selection
    always_comb begin
        if(csr_use_imm)
            csr_source = {{(XLEN-5){1'b0}}, rs1_idx};
        else
            csr_source = rs1_data;
    end
    assign csr_source_zero_present = (rs1_idx != '0);
    always_comb begin
        csr_old_value = '0;
        if (csr_read_enable)
            csr_old_value = csr_old;
    end
    //CSR operation
    always_comb begin
        csr_new_value = csr_old;
        case (csr_op)
            CSR_WRITE: begin
                csr_new_value = csr_source;
            end
            CSR_SET: begin
                csr_new_value = csr_old | csr_source;
            end
            CSR_CLEAR: begin
                csr_new_value = csr_old & ~csr_source;
            end
            default: begin
                csr_new_value = csr_old;
            end
        endcase
    end
    always_comb begin
        csr_write_en = 1'b0;
        if (instr_valid && !exception_valid && csr_write_enable) begin
            case (csr_op)
                CSR_WRITE: begin
                    csr_write_en = 1'b1;
                end
                CSR_SET,
                CSR_CLEAR: begin
                    csr_write_en = csr_source_zero_present;
                end
                default: begin
                    csr_write_en = 1'b0;
                end
            endcase
        end
    end
endmodule
