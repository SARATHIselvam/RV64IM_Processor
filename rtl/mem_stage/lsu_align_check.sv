module lsu_align_check #(
    parameter int XLEN = 64
)(
    //Instruction informations 
    input logic valid,
    input ctrl_pkg::mem_op_t mem_op,
    input logic [2:0] mem_funct3,
    //Effective address
    input logic [XLEN-1:0] effective_addr,
    //existing exception from an older stage
    input pipe_pkg::exception_t incoming_exc,
    //Alignment result
    output logic misaligned,
    //Generated exception
    output pipe_pkg:: exception_t align_exc
    );
    import ctrl_pkg::*;
    import pipe_pkg::*;
    logic [1:0] access_size;
    logic access_size_valid;
    logic is_load;
    logic is_store;
    always_comb begin
        access_size = 2'd0;
        access_size_valid = 1'b0;
        misaligned = 1'b0;
        align_exc = '0;
        is_load  = (mem_op == MEM_LOAD);
        is_store = (mem_op == MEM_STORE);
        //Qualify memory operation
        if (valid && !incoming_exc.valid && (is_load || is_store)) begin
            //Determine access size
            case(mem_funct3)
                3'b000: begin access_size = 2'd0; access_size_valid = 1'b1; end
                3'b001: begin access_size = 2'd1; access_size_valid = 1'b1; end
                3'b010: begin access_size = 2'd2; access_size_valid = 1'b1; end
                3'b011: begin access_size = 2'd3; access_size_valid = 1'b1; end
                3'b100: begin
                    if (is_load)
                        access_size = 2'd0;
                        access_size_valid = 1'b1;
                end
                3'b101: begin
                    if (is_load)
                        access_size = 2'd1;
                        access_size_valid = 1'b1;
                end
                3'b110: begin
                    if (is_load)
                        access_size = 2'd2;
                        access_size_valid = 1'b1;
                end
                default: access_size_valid = 1'd0;
            endcase
            //natural alignment check
            if (access_size_valid) begin
                case (access_size)
                    2'd0: misaligned = 1'b0;
                    2'd1: misaligned = effective_addr[0];
                    2'd2: misaligned = |effective_addr[1:0];
                    2'd3: misaligned = |effective_addr[2:0];
                    default: misaligned = 1'b0;
                endcase
            end
            //generate exception
            if (misaligned) begin
                align_exc.valid = 1'b1;
                if (is_load)
                    align_exc.cause = XLEN'(4);
                else
                    align_exc.cause = XLEN'(6);
                align_exc.tval = effective_addr;
            end
        end
    end
endmodule
