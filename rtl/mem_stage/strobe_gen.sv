module strobe_gen(
    input logic [2:0] mem_funct3,
    input logic [2:0] addr_offset,
    output logic [7:0] req_strb
    );
    always_comb begin
        req_strb = 8'b0000_0000;
        case(mem_funct3)
            3'b000: begin
                req_strb = 8'b0000_0001 << addr_offset;
            end
            3'b001: begin
                req_strb = 8'b0000_0011 << addr_offset;
            end
            3'b010: begin
                req_strb = 8'b0000_1111 << addr_offset;
            end
            3'b011: begin
                req_strb = 8'b1111_1111;
            end
            default: begin
                req_strb = 8'b0000_0000;
            end
        endcase
    end
endmodule
