module event_arbiter(
    input logic rst,//Global control
    //Architectural control events
    input logic mem_trap_valid,
    input logic ex_redirect_valid,
    //Pipeline stall requests
    input logic mem_block,
    input logic md_stall,
    input logic ex_operand_stall,
    input logic decode_hazard,
    //arbitration result
    output ctrl_pkg::pipeline_event_t selected_event,
    //Selected event indicator
    output logic trap_selected,
    output logic ex_redirect_selected,
    output logic mem_block_selected,
    output logic md_stall_selected,
    output logic ex_operand_stall_selected,
    output logic decode_hazard_selected,
    output logic normal_selected,
    // Older trap kills the younger EX instruction
    output logic ex_kill
    );
    import ctrl_pkg::*;
    always_comb begin
        selected_event = EVT_NORMAL;
        trap_selected = 1'b0;
        ex_redirect_selected = 1'b0;
        mem_block_selected = 1'b0;
        md_stall_selected = 1'b0;
        ex_operand_stall_selected = 1'b0;
        decode_hazard_selected = 1'b0;
        normal_selected = 1'b0;
        ex_kill = 1'b0;
        //Priority 1: Reset
        if(rst) begin
            selected_event = EVT_RESET;
        end
        //Priority 2: Older MEM-Stage trap
        else if (mem_trap_valid) begin
            selected_event = EVT_TRAP;
            trap_selected = 1'b1;
            ex_kill = 1'b1;
        end
        //priority 3: EX stage redirect
        else if (ex_redirect_valid) begin
            selected_event = EVT_EX_REDIRECT;
            ex_redirect_selected = 1'b1;
        end
        //priority 4: MEM backpressure
        else if (mem_block) begin
            selected_event = EVT_MEM_BLOCK;
            mem_block_selected = 1'b1;
        end
        //priority 5: Iterative M operation
        else if (md_stall) begin
            selected_event = EVT_MD_STALL;
            md_stall_selected = 1'b1;
        end
        //priority 6: EX operand unavailable
        else if(ex_operand_stall) begin
            selected_event = EVT_EX_OPERAND_STALL;
            ex_operand_stall_selected = 1'b1;
        end
        //priority 7: Decode stage hazard
        else if (decode_hazard) begin
            selected_event = EVT_DECODE_HAZARD;
            decode_hazard_selected = 1'b1;
        end
        //Priority 8: Normal pipeline operation
        else begin
            selected_event = EVT_NORMAL;
            normal_selected = 1'b1;
        end
    end
endmodule
//priority 1: Reset
//priority 2: MEM_TRAP (because the oldest faulting instruction in the MEM stage)----|_Architectural control events
//priority 3: EX redirect (older than the instructions in the ID and IF)-------------|
//priority 4: EX kill request from older instructions prevent the younger instruction from committing
//Priority 5: MEM backpressure preserve the older MEM transaction
//priority 6: Iterative M stall (the current EX instruction ongoing shouldnt be disturbed)
//priority 7: EX operand unavailable (Prevent EX from consuming invlaid data)
//Priority 8: Decode Hazard (earliest faulty instruction occurance)
//Priority 9: Normal operation ofcourse
