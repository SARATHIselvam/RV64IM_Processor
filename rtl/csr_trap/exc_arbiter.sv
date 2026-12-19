module exc_arbiter(
    //Exception candidates
    //MEM stage - oldest instruction
    input logic mem_exc_valid,
    input logic [63:0] mem_exc_pc,
    input csr_pkg::cause_t mem_exc_cause,
    input logic [63:0] mem_exc_tval,
    //EX stage = second oldest instruction
    input logic ex_exc_valid,
    input logic [63:0] ex_exc_pc,
    input csr_pkg::cause_t ex_exc_cause,
    input logic [63:0] ex_exc_tval,
    //ID stage = second youngest instruction
    input logic id_exc_valid,
    input logic [63:0] id_exc_pc,
    input csr_pkg::cause_t id_exc_cause,
    input logic [63:0] id_exc_tval,
    //IF stage = youngest instruction
    input logic if_exc_valid,
    input logic [63:0] if_exc_pc,
    input csr_pkg::cause_t if_exc_cause,
    input logic [63:0] if_exc_tval,
    //Selected exception output
    output logic selected_exc_valid,
    output logic [63:0] selected_exc_pc,
    output csr_pkg::cause_t selected_exc_cause,
    output logic [63:0] selected_exc_tval,
    //Selected stage indicators
    output logic mem_exc_selected,
    output logic ex_exc_selected,
    output logic id_exc_selected,
    output logic if_exc_selected
    );
    //age based exception arbitration
    always_comb begin
        selected_exc_valid = 1'b0;
        selected_exc_pc = 64'b0;
        selected_exc_cause = 64'b0;
        selected_exc_tval = 64'b0;
        mem_exc_selected = 1'b0;
        ex_exc_selected = 1'b0;
        id_exc_selected = 1'b0;
        if_exc_selected = 1'b0;
        //MEM Exception
        if (mem_exc_valid) begin
            selected_exc_valid = 1'b1;
            selected_exc_pc = mem_exc_pc;
            selected_exc_cause = mem_exc_cause;
            selected_exc_tval = mem_exc_tval;
            mem_exc_selected = 1'b1;
        end
        //EX exception
        else if (ex_exc_valid) begin
            selected_exc_valid = 1'b1;
            selected_exc_pc = ex_exc_pc;
            selected_exc_cause = ex_exc_cause;
            selected_exc_tval  = ex_exc_tval;
            ex_exc_selected = 1'b1;
        end
        //ID exception
        else if (id_exc_valid) begin
            selected_exc_valid = 1'b1;
            selected_exc_pc = id_exc_pc;
            selected_exc_cause = id_exc_cause;
            selected_exc_tval = id_exc_tval;
            id_exc_selected = 1'b1;
        end
        //IF exception
        else if (if_exc_valid) begin
            selected_exc_valid = 1'b1;
            selected_exc_pc = if_exc_pc;
            selected_exc_cause = if_exc_cause;
            selected_exc_tval = if_exc_tval;
            if_exc_selected = 1'b1;
        end
    end
endmodule
