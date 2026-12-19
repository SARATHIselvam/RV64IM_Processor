module fwd_mux #(
    parameter int XLEN = 64
    )(
    //Original register file operand
    input logic [XLEN -1:0] rf_data,
    input logic [XLEN -1:0] ex_mem_data,
    input logic [XLEN -1:0] mem_wb_data,
    input ctrl_pkg::fwd_sel_t fwd_sel,
    output logic [XLEN -1:0] fwd_data
    );
        import ctrl_pkg::*;
        always_comb begin
            case(fwd_sel)
                FWD_RF:
                    fwd_data = rf_data;
                FWD_EX_MEM:
                    fwd_data = ex_mem_data;
                FWD_MEM_WB:
                    fwd_data = mem_wb_data;
                FWD_INVALID:
                    fwd_data = '0;
                default:
                    fwd_data = '0;
            endcase
        end
endmodule
