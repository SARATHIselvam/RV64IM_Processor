module wb_mux #(
    parameter int XLEN = 64
)(
    input ctrl_pkg:: wb_sel_t wb_sel,
    input logic [XLEN-1:0] ex_result,
    input logic [XLEN-1:0] load_data,
    input logic [XLEN-1:0] pc_plus_4,
    input logic [XLEN-1:0] csr_old,
    output logic [XLEN-1:0] wb_data
);
    import ctrl_pkg::*;
    always_comb begin
        wb_data = '0;
        case (wb_sel)
            WB_EX_RESULT: begin
                wb_data = ex_result;
            end
            WB_MEM_RESULT: begin
                wb_data = load_data;
            end
            WB_PC_PLUS_4: begin
                wb_data = pc_plus_4;
            end
            WB_CSR_OLD: begin
                wb_data = csr_old;
            end
            WB_NONE: begin
                wb_data = '0;
            end
            default: begin
                wb_data = '0;
            end
        endcase
    end
endmodule
