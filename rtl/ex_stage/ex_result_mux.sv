module ex_result_mux #(
    parameter int XLEN = 64
)(
    input logic [XLEN-1:0] alu_result,
    input logic [XLEN-1:0] md_result,
    input logic [XLEN-1:0] effective_addr,
    input logic [XLEN-1:0] link_address,
    input logic [XLEN-1:0] csr_old_value,
    input logic is_md,
    input logic is_memory,
    input logic is_jump,
    input logic is_csr,
    output logic [XLEN-1:0] ex_result
    );
    always_comb begin
        ex_result = '0;
        if(is_md) begin
            ex_result = md_result;
        end
        else if (is_memory) begin
            ex_result = effective_addr;
        end
        else if (is_jump) begin
            ex_result = link_address;
        end
        else if (is_csr) begin
            ex_result = csr_old_value;
        end
        else begin
            ex_result = alu_result;
        end
    end
endmodule
