module target_align_check #(
    parameter int XLEN = 64
)(
    //Candidate control transfer target
    input logic [XLEN -1:0] target,
    //Whether the control transfer is actually taken
    input logic transfer_taken,
    //Target alignment error
    output logic misaligned,
    //Exception metadata
    output pipe_pkg:: exception_t target_exception
    );
    import rv64_pkg::*;
    import pipe_pkg::*;
    localparam xlen_t CAUSE_INSTRUCTION_ADDRESS_MISALIGNED = 64'd0;
    always_comb begin
        misaligned = 1'b0;
        target_exception = '0;
        //Check alignment only for an actual control transfer
        if(transfer_taken && (target[1:0]!= 2'b00)) begin
            misaligned = 1'b1;
            target_exception.valid = 1'b1;
            target_exception.cause = CAUSE_INSTRUCTION_ADDRESS_MISALIGNED;
            target_exception.tval = target;
        end
    end
endmodule
