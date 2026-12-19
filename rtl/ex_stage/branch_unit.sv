module branch_unit #(
    parameter int XLEN = 64
)(
    //instruction validity and exception status
    input logic valid,
    input pipe_pkg::exception_t exc_in,
    //branch and jump controls
    input ctrl_pkg::branch_op_t branch_op,
    input logic is_jal,
    input logic is_jalr,
    //Comparator results
    input logic eq,
    input logic lt,
    input logic ltu,
    //calculated target from target_adder
    input logic [XLEN-1:0] target,
    //alignment checker result
    input logic target_misaligned,
    input pipe_pkg::exception_t target_exception,
    //control transfer decision
    output logic transfer_taken,
    //redirect interface
    output logic redirect_valid,
    output logic [XLEN-1:0] redirect_target,
    //Exception forwarded to EX stage output
    output pipe_pkg::exception_t exc_out
    );
    import ctrl_pkg::*;
    import pipe_pkg::*;
    always_comb begin
        transfer_taken = 1'b0;
        redirect_valid = 1'b0;
        redirect_target = '0;
        exc_out = '0;
        if(valid) begin
            //Lets preserve an exception already associated with this instruction
            if(exc_in.valid) begin
                exc_out = exc_in;
            end
            else begin
                case (branch_op)
                    BR_EQ:
                        transfer_taken = eq;
                    BR_NE:
                        transfer_taken = !eq;
                    BR_LT:
                        transfer_taken = lt;
                    BR_GE:
                        transfer_taken = !lt;
                    BR_LTU:
                        transfer_taken = ltu;
                    BR_GEU:
                        transfer_taken = !ltu;
                    default:
                        transfer_taken = 1'b0;
                endcase
                if(is_jal || is_jalr)
                    transfer_taken = 1'b1;
                if(transfer_taken && target_misaligned) begin
                    exc_out = target_exception;
                end
                else if (transfer_taken) begin
                    redirect_valid = 1'b1;
                    redirect_target = target;
                end
            end
        end
    end
endmodule
