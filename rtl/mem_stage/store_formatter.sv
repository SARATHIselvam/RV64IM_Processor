module store_formatter #(
    parameter int XLEN = 64
)(
    input logic [XLEN-1:0] store_data,
    input logic [2:0] addr_offset,
    input logic [2:0] mem_funct3,
    output logic [XLEN-1:0] req_wdata
);
    always_comb begin
        req_wdata = '0;
        case(mem_funct3)
            //SB: Store Byte
            3'b000: begin
                req_wdata = store_data << (int'(addr_offset) * 8);
            end
            //SH: Store Halfword
            3'b001: begin
                req_wdata = store_data << (int'(addr_offset) * 8);
            end
            //SW: Store Word
            3'b010: begin
                req_wdata = store_data << (int'(addr_offset) * 8);
            end
            //SD: Store Double
            3'b011: begin
                req_wdata = store_data << (int'(addr_offset) * 8);
            end
            default: begin
                req_wdata = '0;
            end
        endcase
    end
endmodule
