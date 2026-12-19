// 32 KiB I-MEM with a tagged request/response port.
//   req : valid/ready, addr, id          rsp : valid, id, data[63:0], error
// Responses carry the request ID. With OOO_SIM = 0 they come back in order one
// cycle after the request (synthesis default). With OOO_SIM = 1 a small
// LFSR-driven release stage returns them in pseudo-random order with random
// gaps, to exercise the fetch reorder buffer; every ID is returned exactly once.
module imem_wrap #(
    parameter int ADDR_W = 64,
    parameter int DATA_W = 64,
    parameter int MEM_BYTES = 32768,
    parameter string INIT_FILE = "",
    parameter int ID_W = 2,
    parameter bit OOO_SIM = 1'b0
)(
    input  logic              clk,
    input  logic              rst,
    input  logic              imem_req_valid,
    output logic              imem_req_ready,
    input  logic [ADDR_W-1:0] imem_req_addr,
    input  logic [ID_W-1:0]   imem_req_id,
    output logic              imem_rsp_valid,
    input  logic              imem_rsp_ready,
    output logic [ID_W-1:0]   imem_rsp_id,
    output logic [DATA_W-1:0] imem_rsp_data,
    output logic              imem_rsp_error
);
    localparam int BYTES_PER_WORD = DATA_W/8;
    localparam int WORD_COUNT = MEM_BYTES / BYTES_PER_WORD;
    localparam int INDEX_W = $clog2(WORD_COUNT);
    localparam int OFFSET_W = $clog2(BYTES_PER_WORD);
    localparam int SLOTS = 1 << ID_W;

    logic [DATA_W-1:0] imem [0:WORD_COUNT-1];

    initial if (INIT_FILE != "") $readmemh(INIT_FILE, imem);

    logic [INDEX_W-1:0] word_index;
    logic address_valid, req_fire;
    assign word_index    = imem_req_addr[OFFSET_W + INDEX_W - 1 : OFFSET_W];
    assign address_valid = (imem_req_addr[ADDR_W-1 : OFFSET_W + INDEX_W] == '0);
    assign req_fire      = imem_req_valid && imem_req_ready;

    // read stage
    logic st_valid_q, st_err_q; logic [ID_W-1:0] st_id_q; logic [DATA_W-1:0] st_data_q;
    always_ff @(posedge clk) begin
        if (rst) st_valid_q <= 1'b0;
        else begin
            st_valid_q <= req_fire;
            if (req_fire) begin
                st_id_q   <= imem_req_id;
                st_data_q <= address_valid ? imem[word_index] : '0;
                st_err_q  <= !address_valid;
            end
        end
    end

    generate
    if (!OOO_SIM) begin : g_inorder
        assign imem_req_ready = !rst;
        assign imem_rsp_valid = st_valid_q;
        assign imem_rsp_id    = st_id_q;
        assign imem_rsp_data  = st_data_q;
        assign imem_rsp_error = st_err_q;
    end else begin : g_ooo
        logic [SLOTS-1:0] sv_q, serr_q;
        logic [DATA_W-1:0] sdata_q [SLOTS];
        logic [15:0] lfsr_q;
        logic [ID_W:0] inflight_q;
        logic [ID_W-1:0] pick; logic found;
        always_comb begin
            found = 1'b0; pick = '0;
            for (int k = 0; k < SLOTS; k++) begin
                logic [ID_W-1:0] j;
                j = lfsr_q[ID_W-1:0] + ID_W'(k);
                if (!found && sv_q[j]) begin found = 1'b1; pick = j; end
            end
        end
        assign imem_req_ready = !rst && (inflight_q != SLOTS);
        assign imem_rsp_valid = found && (lfsr_q[5] | lfsr_q[6]);
        assign imem_rsp_id    = pick;
        assign imem_rsp_data  = sdata_q[pick];
        assign imem_rsp_error = serr_q[pick];
        always_ff @(posedge clk) begin
            if (rst) begin sv_q <= '0; lfsr_q <= 16'hACE1; inflight_q <= '0; end
            else begin
                lfsr_q <= {lfsr_q[14:0], lfsr_q[15] ^ lfsr_q[13] ^ lfsr_q[12] ^ lfsr_q[10]};
                if (imem_rsp_valid && imem_rsp_ready) sv_q[pick] <= 1'b0;
                if (st_valid_q) begin
                    sv_q[st_id_q] <= 1'b1; sdata_q[st_id_q] <= st_data_q; serr_q[st_id_q] <= st_err_q;
                end
                inflight_q <= inflight_q + (req_fire ? 1'b1 : 1'b0)
                                         - ((imem_rsp_valid && imem_rsp_ready) ? 1'b1 : 1'b0);
            end
        end
    end
    endgenerate
endmodule
