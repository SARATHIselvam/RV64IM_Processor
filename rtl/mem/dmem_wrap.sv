module dmem_wrap#(
    parameter int ADDR_W = 64,
    parameter int DATA_W = 64,
    parameter int MEM_BYTES = 32768,
    parameter logic [ADDR_W-1:0] BASE_ADDR = 64'h0000_0000_0000_8000,
    parameter string INIT_FILE = ""
)(
    input logic clk,
    input logic rst,
    //Data memory request interface
    input logic dmem_req_valid,
    output logic dmem_req_ready,
    input logic [ADDR_W-1:0] dmem_req_addr,
    input logic dmem_req_write,
    input logic [DATA_W-1:0] dmem_req_wdata,
    input logic [DATA_W/8-1:0] dmem_req_strb,
    //data memory response interface
    output logic dmem_rsp_valid,
    output logic [DATA_W -1:0] dmem_rsp_rdata,
    output logic dmem_rsp_error
    );
    //Memory organization
    localparam int BYTE_LANES =  DATA_W / 8;
    localparam int WORD_COUNT = MEM_BYTES / BYTE_LANES;
    localparam int OFFSET_W = $clog2(BYTE_LANES);
    localparam int INDEX_W  = $clog2(WORD_COUNT);
    logic [DATA_W-1:0] dmem [0:WORD_COUNT-1];
    //internal control
    logic req_fire;
    logic address_in_range;
    logic [ADDR_W-1:0] relative_addr;
    logic [INDEX_W-1:0] word_index;
    logic rsp_valid_q;
    logic [DATA_W -1 :0] rsp_rdata_q;
    logic rsp_error_q;
    //Initialization
    initial begin
        if (INIT_FILE != "") begin
            $readmemh(INIT_FILE, dmem);
        end
    end
    //request address validation
    always_comb begin
        address_in_range = 1'b0;
        relative_addr = dmem_req_addr - BASE_ADDR;
        word_index = relative_addr[OFFSET_W + INDEX_W - 1 : OFFSET_W];
        if (dmem_req_addr >= BASE_ADDR && dmem_req_addr < (BASE_ADDR + ADDR_W'(MEM_BYTES))) begin
            address_in_range = 1'b1;
        end
    end
    //request handshake
    //do not accept another request while the previous response is being presented
    assign dmem_req_ready = !rst;
    assign req_fire = dmem_req_valid && dmem_req_ready;
    //response outputs
    assign dmem_rsp_valid = rsp_valid_q;
    assign dmem_rsp_rdata = rsp_rdata_q;
    assign dmem_rsp_error = rsp_error_q;
    //memory operation
    always_ff @(posedge clk) begin
        if(rst) begin
            rsp_valid_q <= 1'b0;
            rsp_rdata_q <= '0;
            rsp_error_q <= 1'b0;
        end
        else begin
            rsp_valid_q <= 1'b0;
            if(req_fire) begin
                //invalide address or misalignment
                if(!address_in_range) begin
                    rsp_valid_q <= 1'b1;
                    rsp_rdata_q <= '0;
                    rsp_error_q <= 1'b1;
                end
                //valid memory access
                else begin
                    rsp_valid_q <= 1'b1;
                    rsp_error_q <= 1'b0;
                    //store operation
                    if(dmem_req_write) begin
                        for (int lane =0; lane < BYTE_LANES; lane++) begin
                            if(dmem_req_strb[lane]) begin
                                dmem[word_index][lane*8+:8] <= dmem_req_wdata[lane*8+:8];
                            end
                        end
                        //store response carry no architecturally meaningful data
                        rsp_rdata_q <= '0;
                    end
                    //load operation
                    else begin
                        rsp_rdata_q <= dmem[word_index];
                    end
                end
            end
        end
    end
endmodule
