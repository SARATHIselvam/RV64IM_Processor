module retire_unit (
    input logic valid,
    input pipe_pkg::exception_t exc,
    input logic wb_commit,
    output logic retire_valid
);
    always_comb begin
        retire_valid = 1'b0;
        if (valid && !exc.valid && wb_commit) begin
            retire_valid = 1'b1;
        end
    end
endmodule
