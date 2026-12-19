module wb_stage #(
    parameter int XLEN = 64
)(
    // Registered MEM/WB pipeline input
    input  pipe_pkg::mem_wb_t mem_wb_in,
    // WB commit control
    input  logic wb_commit,
    // Register file write interface
    output rv64_pkg::reg_idx_t rf_waddr,
    output logic [XLEN-1:0]    rf_wdata,
    output logic              rf_we,
    // Retirement interface
    output logic              retire_valid
);
    import pipe_pkg::*;
    // ------------------------------------------------
    // Internal WB signals
    // ------------------------------------------------
    logic [XLEN-1:0] wb_data;
    // ------------------------------------------------
    // 1. Write Back Multiplexer
    // ------------------------------------------------
    wb_mux #(
        .XLEN(XLEN)
    ) u_wb_mux (
        .wb_sel     (mem_wb_in.wb_sel),
        .ex_result  (mem_wb_in.ex_result),
        .load_data  (mem_wb_in.load_data),
        .pc_plus_4  (mem_wb_in.pc_plus_4),
        .csr_old    (mem_wb_in.csr_old),
        .wb_data    (wb_data)
    );
    // ------------------------------------------------
    // 2. Register File Write Controller
    // ------------------------------------------------
    rf_write_ctrl u_rf_write_ctrl (
        .valid      (mem_wb_in.valid),
        .wb_commit  (wb_commit),
        .reg_write  (mem_wb_in.reg_write),
        .exc        (mem_wb_in.exc),
        .rd         (mem_wb_in.rd),
        .rf_we      (rf_we)
    );
    // ------------------------------------------------
    // 3. Retirement Unit
    // ------------------------------------------------
    retire_unit u_retire_unit (
        .valid          (mem_wb_in.valid),
        .exc            (mem_wb_in.exc),
        .wb_commit      (wb_commit),
        .retire_valid   (retire_valid)
    );
    // ------------------------------------------------
    // Register File Outputs
    // ------------------------------------------------
    assign rf_waddr = mem_wb_in.rd;
    assign rf_wdata = wb_data;
endmodule
