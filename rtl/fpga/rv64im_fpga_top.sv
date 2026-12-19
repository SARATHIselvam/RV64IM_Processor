// Synthesis top level: the SoC has several hundred monitor outputs (for the testbenches).
// This wrapper brings out only clock, an active-low reset and four LEDs.
// The LEDs are registered parity bits of the monitor buses, so synthesis keeps the
// whole processor and the memories instead of removing "unused" logic.
module rv64im_fpga_top (
    input  logic       clk,
    input  logic       rst_n,
    output logic [3:0] led
);
    logic [1:0] rst_q;                       // asynchronous assert, synchronous release
    always_ff @(posedge clk or negedge rst_n)
        if (!rst_n) rst_q <= 2'b11;
        else        rst_q <= {rst_q[0], 1'b0};

    logic        i_v, i_r, i_f, ir_v, ir_r, ir_e, d_v, d_r, d_f, d_w, dr_v, dr_e;
    logic [1:0]  i_id, ir_id;
    logic [63:0] i_a, ir_d, d_a, d_wd, dr_d;
    logic [7:0]  d_s;

    rv64im_soc #(.IMEM_INIT_FILE("program_imem.mem"), .DMEM_INIT_FILE("")) u_soc (
        .clk(clk), .rst(rst_q[1]),
        .software_irq_pending(1'b0), .timer_irq_pending(1'b0), .external_irq_pending(1'b0),
        .mon_imem_req_id(i_id), .mon_imem_rsp_id(ir_id),
        .mon_imem_req_valid(i_v), .mon_imem_req_ready(i_r), .mon_imem_req_addr(i_a), .mon_imem_req_fire(i_f),
        .mon_imem_rsp_valid(ir_v), .mon_imem_rsp_ready(ir_r), .mon_imem_rsp_data(ir_d), .mon_imem_rsp_error(ir_e),
        .mon_dmem_req_valid(d_v), .mon_dmem_req_ready(d_r), .mon_dmem_req_fire(d_f), .mon_dmem_req_addr(d_a),
        .mon_dmem_req_write(d_w), .mon_dmem_req_wdata(d_wd), .mon_dmem_req_strb(d_s),
        .mon_dmem_rsp_valid(dr_v), .mon_dmem_rsp_rdata(dr_d), .mon_dmem_rsp_error(dr_e));

    always_ff @(posedge clk) begin
        led[0] <= ^{d_wd, d_a, d_s, d_w, d_v};
        led[1] <= ^{i_a, i_id, i_v};
        led[2] <= ^{dr_d, ir_d};
        led[3] <= ^{i_f, d_f, ir_e, dr_e, ir_id};
    end
endmodule
