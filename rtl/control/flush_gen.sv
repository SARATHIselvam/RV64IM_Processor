module flush_gen(
    input logic trap_selected,
    input logic ex_redirect_selected,
    input logic decode_hazard_selected,
    output logic flush_if_id,
    output logic flush_id_ex
    );
    always_comb begin
        flush_if_id = 1'b0;
        flush_id_ex = 1'b0;
        //older mem trap
        if(trap_selected) begin
            flush_if_id = 1'b1;
            flush_id_ex = 1'b1;
        end
        //EX branch/JAL/JALR/MRET redirect
        else if (ex_redirect_selected) begin
            flush_if_id = 1'b1;
            flush_id_ex = 1'b1;
        end
        //Load-use or CSR interlock
         else if (decode_hazard_selected) begin
            // Keep the instruction in IF/ID.
            flush_if_id = 1'b0;
            // Insert bubble into ID/EX.
            flush_id_ex = 1'b1;
        end
    end
endmodule
