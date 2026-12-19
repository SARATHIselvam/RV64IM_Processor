module stall_hold_logic (
    //Arbitration result
    input ctrl_pkg::pipeline_event_t selected_event,
    //Redirect / flush conditions
    input logic trap_selected,
    input logic ex_redirect_selected,
    //Pipeline enables
    output logic pc_enable,
    output logic if_id_enable,
    //holds
    output logic id_ex_hold,
    output logic ex_mem_hold,
    output logic mem_wb_hold,
    //Stage advancement indicators
    output logic ex_advance,
    output logic mem_advance
);
    import ctrl_pkg::*;
    always_comb begin
        //normal pipeline progression
        pc_enable = 1'b1;
        if_id_enable = 1'b1;
        id_ex_hold = 1'b0;
        ex_mem_hold = 1'b0;
        mem_wb_hold = 1'b0;
        ex_advance = 1'b1;
        mem_advance = 1'b1;
        if (selected_event == EVT_RESET) begin
            pc_enable = 1'b0;
            if_id_enable = 1'b0;
            id_ex_hold = 1'b1;
            ex_mem_hold = 1'b1;
            mem_wb_hold = 1'b1;
            ex_advance = 1'b0;
            mem_advance = 1'b0;
        end
        else if (trap_selected) begin
            //Permit trap redirect.
            pc_enable = 1'b1;
            if_id_enable = 1'b1;
            id_ex_hold = 1'b0;
            ex_mem_hold = 1'b0;
            mem_wb_hold = 1'b0;
            ex_advance = 1'b0;
            mem_advance = 1'b1;
        end
        else if (ex_redirect_selected) begin
            pc_enable = 1'b1;
            if_id_enable = 1'b1;
            id_ex_hold = 1'b0;
            ex_mem_hold = 1'b0;
            mem_wb_hold = 1'b0;
            ex_advance = 1'b1;
            mem_advance = 1'b1;
        end
        //MEM backpressure
        else if (selected_event == EVT_MEM_BLOCK) begin
            //Stop younger instruction progression.
            pc_enable = 1'b0;
            if_id_enable = 1'b0;
            id_ex_hold = 1'b1;
            ex_mem_hold = 1'b1;
            mem_wb_hold  = 1'b0;
            ex_advance = 1'b0;
            mem_advance  = 1'b0;
        end
        //Iterative M operation
        else if (selected_event == EVT_MD_STALL) begin
            pc_enable = 1'b0;
            if_id_enable = 1'b0;
            //Preserve the iterative M instruction.
            id_ex_hold = 1'b1;
            //Older instructions must continue draining.
            ex_mem_hold = 1'b0;
            mem_wb_hold = 1'b0;
            ex_advance = 1'b0;
            mem_advance  = 1'b1;
        end
        //EX operand unavailable
        else if (selected_event == EVT_EX_OPERAND_STALL) begin
            pc_enable = 1'b0;
            if_id_enable = 1'b0;
            id_ex_hold = 1'b1;
            ex_mem_hold = 1'b0;
            mem_wb_hold = 1'b0;
            ex_advance = 1'b0;
            mem_advance = 1'b1;
        end
        //Decode-stage hazard
        else if (selected_event == EVT_DECODE_HAZARD) begin
            pc_enable = 1'b0;
            if_id_enable = 1'b0;
            // insert bubble into ID/EX.
            id_ex_hold = 1'b0;
            // Older EX instruction advances.
            ex_mem_hold = 1'b0;
            mem_wb_hold = 1'b0;
            ex_advance = 1'b1;
            mem_advance = 1'b1;
        end
        //Normal operation
        else begin
            pc_enable = 1'b1;
            if_id_enable = 1'b1;
            id_ex_hold = 1'b0;
            ex_mem_hold = 1'b0;
            mem_wb_hold = 1'b0;
            ex_advance = 1'b1;
            mem_advance = 1'b1;
        end
    end
endmodule
