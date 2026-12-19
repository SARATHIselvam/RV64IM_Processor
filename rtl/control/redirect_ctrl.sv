module redirect_ctrl(
    input logic trap_selected,
    input logic ex_redirect_selected,
    input logic mret_selected,
    input ctrl_pkg::pc_sel_t ex_redirect_pc_sel,
    output ctrl_pkg::pc_sel_t pc_sel,
    output logic pc_redirect_valid
    );
    import ctrl_pkg ::*;
    always_comb  begin
        pc_sel = PC_PLUS_4;
        pc_redirect_valid = 1'b0;
        if(trap_selected) begin
            pc_sel = PC_TRAP;
            pc_redirect_valid = 1'b1;
        end
        else if (mret_selected) begin
            pc_sel = PC_MRET;
            pc_redirect_valid = 1'b1;
        end
        else if (ex_redirect_selected) begin
            pc_sel = ex_redirect_pc_sel;
            pc_redirect_valid = 1'b1;
        end
    end
endmodule
