module rf_write_ctrl (
    input logic valid,
    input logic wb_commit,
    input logic reg_write,
    input pipe_pkg::exception_t exc,
    input rv64_pkg::reg_idx_t rd,
    output logic rf_we
);
    always_comb begin
        rf_we = 1'b0;
        if (valid && wb_commit && reg_write && !exc.valid && (rd != 5'd0)) begin
            rf_we = 1'b1;
        end
    end
endmodule
