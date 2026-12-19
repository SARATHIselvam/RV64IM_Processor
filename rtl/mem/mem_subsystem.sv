module mem_subsystem #(
    parameter int ADDR_W = 64,
    parameter int DATA_W = 64,
    parameter int IMEM_BYTES = 32768,
    parameter int DMEM_BYTES = 32768,
    parameter logic [ADDR_W-1:0] DMEM_BASE_ADDR =
        64'h0000_0000_0000_8000,
    parameter string IMEM_INIT_FILE = "program_imem.mem",   // synthesis: add program_imem.mem to the project sources
    parameter string DMEM_INIT_FILE = "",
    parameter int IMEM_ID_W = 2,
    parameter bit IMEM_OOO_SIM = 1'b0
)(
    input logic clk,
    input logic rst,
    // =================================================
    // Instruction memory interface - processor side
    // =================================================
    input  logic                  imem_req_valid,
    output logic                  imem_req_ready,
    input  logic [ADDR_W-1:0]     imem_req_addr,
    input  logic [IMEM_ID_W-1:0] imem_req_id,
    output logic                  imem_rsp_valid,
    input  logic                  imem_rsp_ready,
        output logic [IMEM_ID_W-1:0] imem_rsp_id,
    output logic [DATA_W-1:0]     imem_rsp_data,
    output logic                  imem_rsp_error,
    // =================================================
    // Data memory interface - processor side
    // =================================================
    input  logic                  dmem_req_valid,
    output logic                  dmem_req_ready,
    input  logic [ADDR_W-1:0]     dmem_req_addr,
    input  logic                  dmem_req_write,
    input  logic [DATA_W-1:0]     dmem_req_wdata,
    input  logic [DATA_W/8-1:0]   dmem_req_strb,
    output logic                  dmem_rsp_valid,
    output logic [DATA_W-1:0]     dmem_rsp_rdata,
    output logic                  dmem_rsp_error
);
    // =================================================
    // Instruction memory instance
    // =================================================
    imem_wrap #(
        .ADDR_W    (ADDR_W),
        .DATA_W    (DATA_W),
        .MEM_BYTES (IMEM_BYTES),
        .INIT_FILE (IMEM_INIT_FILE),
        .ID_W (IMEM_ID_W),
        .OOO_SIM (IMEM_OOO_SIM)
    ) u_imem_wrap (
        .clk             (clk),
        .rst             (rst),
        // Request interface
        .imem_req_valid  (imem_req_valid),
        .imem_req_ready  (imem_req_ready),
        .imem_req_addr   (imem_req_addr),
        .imem_req_id (imem_req_id),
        // Response interface
        .imem_rsp_valid  (imem_rsp_valid),
        .imem_rsp_ready  (imem_rsp_ready),
        .imem_rsp_id (imem_rsp_id),
        .imem_rsp_data   (imem_rsp_data),
        .imem_rsp_error  (imem_rsp_error)
    );
    // =================================================
    // Data memory instance
    // =================================================
    dmem_wrap #(
        .ADDR_W    (ADDR_W),
        .DATA_W    (DATA_W),
        .MEM_BYTES (DMEM_BYTES),
        .BASE_ADDR (DMEM_BASE_ADDR),
        .INIT_FILE (DMEM_INIT_FILE)
    ) u_dmem_wrap (
        .clk             (clk),
        .rst             (rst),
        // Request interface
        .dmem_req_valid  (dmem_req_valid),
        .dmem_req_ready  (dmem_req_ready),
        .dmem_req_addr   (dmem_req_addr),
        .dmem_req_write  (dmem_req_write),
        .dmem_req_wdata  (dmem_req_wdata),
        .dmem_req_strb   (dmem_req_strb),
        // Response interface
        .dmem_rsp_valid  (dmem_rsp_valid),
        .dmem_rsp_rdata  (dmem_rsp_rdata),
        .dmem_rsp_error  (dmem_rsp_error)
    );
endmodule
