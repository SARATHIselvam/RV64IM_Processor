module rv64im_soc #(
    // =================================================
    // PROCESSOR CONFIGURATION
    // =================================================
    parameter logic [63:0] RESET_PC = 64'h0000_0000_0000_0000,
    parameter int unsigned FETCH_ID_W = 2,
    parameter bit IMEM_OOO_SIM = 1'b0,
    parameter logic [63:0] MVENDORID_VALUE = 64'd0,
    parameter logic [63:0] MARCHID_VALUE   = 64'd0,
    parameter logic [63:0] MIMPID_VALUE    = 64'd0,
    parameter logic [63:0] MHARTID_VALUE  = 64'd0,
    // =================================================
    // MEMORY CONFIGURATION
    // =================================================
    parameter int unsigned IMEM_BYTES = 32768,
    parameter int unsigned DMEM_BYTES = 32768,
    parameter logic [63:0] DMEM_BASE_ADDR =
        64'h0000_0000_0000_8000,
    parameter string IMEM_INIT_FILE = "program_imem.mem",   // synthesis: add program_imem.mem to the project sources
    parameter string DMEM_INIT_FILE = ""
)(
    // =================================================
    // SYSTEM INPUTS
    // =================================================
    input logic clk,
    input logic rst,
    // =================================================
    // INTERRUPT INPUTS
    // =================================================
    input logic software_irq_pending,
    input logic timer_irq_pending,
    input logic external_irq_pending,
    // =================================================
    // INSTRUCTION MEMORY MONITOR OUTPUTS
    // =================================================
    output logic [FETCH_ID_W-1:0] mon_imem_req_id,
    output logic [FETCH_ID_W-1:0] mon_imem_rsp_id,
    output logic        mon_imem_req_valid,
    output logic        mon_imem_req_ready,
    output logic [63:0] mon_imem_req_addr,
    output logic        mon_imem_req_fire,
    output logic        mon_imem_rsp_valid,
    output logic        mon_imem_rsp_ready,
    output logic [63:0] mon_imem_rsp_data,
    output logic        mon_imem_rsp_error,
    // =================================================
    // DATA MEMORY MONITOR OUTPUTS
    // =================================================
    output logic        mon_dmem_req_valid,
    output logic        mon_dmem_req_ready,
    output logic        mon_dmem_req_fire,
    output logic [63:0] mon_dmem_req_addr,
    output logic        mon_dmem_req_write,
    output logic [63:0] mon_dmem_req_wdata,
    output logic [7:0]  mon_dmem_req_strb,
    output logic        mon_dmem_rsp_valid,
    output logic [63:0] mon_dmem_rsp_rdata,
    output logic        mon_dmem_rsp_error
);
    // =================================================
    // 1. INTERNAL INSTRUCTION MEMORY INTERFACE
    // =================================================
    logic        imem_req_valid;
    logic        imem_req_ready;
    logic [63:0] imem_req_addr;
    logic [FETCH_ID_W-1:0] imem_req_id, imem_rsp_id;
    logic        imem_rsp_valid;
    logic        imem_rsp_ready;
    logic [63:0] imem_rsp_data;
    logic        imem_rsp_error;
    // =================================================
    // 2. INTERNAL DATA MEMORY INTERFACE
    // =================================================
    logic        dmem_req_valid;
    logic        dmem_req_ready;
    logic [63:0] dmem_req_addr;
    logic        dmem_req_write;
    logic [63:0] dmem_req_wdata;
    logic [7:0]  dmem_req_strb;
    logic        dmem_rsp_valid;
    logic [63:0] dmem_rsp_rdata;
    logic        dmem_rsp_error;
    // =================================================
    // 3. RV64IM PROCESSOR CORE
    // =================================================
    rv64im_core #(
        .RESET_PC        (RESET_PC),
        .FETCH_ID_W (FETCH_ID_W),
        .DMEM_BASE_ADDR (DMEM_BASE_ADDR),
        .DMEM_BYTES (DMEM_BYTES),
        .MVENDORID_VALUE (MVENDORID_VALUE),
        .MARCHID_VALUE   (MARCHID_VALUE),
        .MIMPID_VALUE    (MIMPID_VALUE),
        .MHARTID_VALUE   (MHARTID_VALUE)
    ) u_rv64im_core (
        // Global
        .clk                    (clk),
        .rst                    (rst),
        // Instruction memory request
        .imem_req_valid         (imem_req_valid),
        .imem_req_ready         (imem_req_ready),
        .imem_req_addr          (imem_req_addr),
        .imem_req_id (imem_req_id),
        // Instruction memory response
        .imem_rsp_valid         (imem_rsp_valid),
        .imem_rsp_ready         (imem_rsp_ready),
        .imem_rsp_id (imem_rsp_id),
        .imem_rsp_data          (imem_rsp_data),
        .imem_rsp_error         (imem_rsp_error),
        // Data memory request
        .dmem_req_valid         (dmem_req_valid),
        .dmem_req_ready         (dmem_req_ready),
        .dmem_req_addr          (dmem_req_addr),
        .dmem_req_write         (dmem_req_write),
        .dmem_req_wdata         (dmem_req_wdata),
        .dmem_req_strb          (dmem_req_strb),
        // Data memory response
        .dmem_rsp_valid         (dmem_rsp_valid),
        .dmem_rsp_rdata         (dmem_rsp_rdata),
        .dmem_rsp_error         (dmem_rsp_error),
        // Interrupt inputs
        .software_irq_pending   (software_irq_pending),
        .timer_irq_pending     (timer_irq_pending),
        .external_irq_pending  (external_irq_pending)
    );
    // =================================================
    // 4. ON-CHIP MEMORY SUBSYSTEM
    // =================================================
    mem_subsystem #(
        .ADDR_W          (64),
        .DATA_W          (64),
        .IMEM_BYTES      (IMEM_BYTES),
        .DMEM_BYTES      (DMEM_BYTES),
        .DMEM_BASE_ADDR  (DMEM_BASE_ADDR),
        .IMEM_INIT_FILE  (IMEM_INIT_FILE),
        .IMEM_ID_W (FETCH_ID_W),
        .IMEM_OOO_SIM (IMEM_OOO_SIM),
        .DMEM_INIT_FILE  (DMEM_INIT_FILE)
    ) u_mem_subsystem (
        .clk                (clk),
        .rst                (rst),
        // Instruction memory request
        .imem_req_valid     (imem_req_valid),
        .imem_req_ready     (imem_req_ready),
        .imem_req_addr      (imem_req_addr),
        .imem_req_id (imem_req_id),
        // Instruction memory response
        .imem_rsp_valid     (imem_rsp_valid),
        .imem_rsp_ready     (imem_rsp_ready),
        .imem_rsp_id (imem_rsp_id),
        .imem_rsp_data      (imem_rsp_data),
        .imem_rsp_error     (imem_rsp_error),
        // Data memory request
        .dmem_req_valid     (dmem_req_valid),
        .dmem_req_ready     (dmem_req_ready),
        .dmem_req_addr      (dmem_req_addr),
        .dmem_req_write     (dmem_req_write),
        .dmem_req_wdata     (dmem_req_wdata),
        .dmem_req_strb      (dmem_req_strb),
        // Data memory response
        .dmem_rsp_valid     (dmem_rsp_valid),
        .dmem_rsp_rdata     (dmem_rsp_rdata),
        .dmem_rsp_error     (dmem_rsp_error)
    );
    // =================================================
    // 5. INSTRUCTION MEMORY MONITOR CONNECTIONS
    // =================================================
    assign mon_imem_req_valid = imem_req_valid;
    assign mon_imem_req_ready = imem_req_ready;
    assign mon_imem_req_addr  = imem_req_addr;
    assign mon_imem_req_id = imem_req_id;
    assign mon_imem_rsp_id = imem_rsp_id;
    assign mon_imem_req_fire =
        imem_req_valid && imem_req_ready;
    assign mon_imem_rsp_valid = imem_rsp_valid;
    assign mon_imem_rsp_ready = imem_rsp_ready;
    assign mon_imem_rsp_data  = imem_rsp_data;
    assign mon_imem_rsp_error = imem_rsp_error;
    // =================================================
    // 6. DATA MEMORY MONITOR CONNECTIONS
    // =================================================
    assign mon_dmem_req_valid = dmem_req_valid;
    assign mon_dmem_req_ready = dmem_req_ready;
    assign mon_dmem_req_fire =
        dmem_req_valid && dmem_req_ready;
    assign mon_dmem_req_addr  = dmem_req_addr;
    assign mon_dmem_req_write = dmem_req_write;
    assign mon_dmem_req_wdata = dmem_req_wdata;
    assign mon_dmem_req_strb  = dmem_req_strb;
    assign mon_dmem_rsp_valid = dmem_rsp_valid;
    assign mon_dmem_rsp_rdata = dmem_rsp_rdata;
    assign mon_dmem_rsp_error = dmem_rsp_error;
endmodule
