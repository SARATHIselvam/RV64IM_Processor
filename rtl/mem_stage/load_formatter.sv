module load_formatter #(
    parameter int XLEN = 64
)(
    input logic [XLEN-1:0] mem_rdata,
    input logic [2:0] addr_offset,
    input logic [2:0] mem_funct3,
    output logic [XLEN-1:0] load_data
    );
    logic [63:0] shifted_data;
    always_comb begin
        shifted_data = '0;
        load_data = '0;
        shifted_data = mem_rdata >> (int'(addr_offset) * 8);
        case(mem_funct3)
            3'b000: begin //LB
                load_data = {{(XLEN-8){shifted_data[7]}}, shifted_data[7:0]};
            end
            3'b001: begin //LH
                load_data = {{(XLEN-16){shifted_data[15]}}, shifted_data[15:0]};
            end
            3'b010: begin //LW
                load_data = {{(XLEN-32){shifted_data[31]}}, shifted_data[31:0]};
            end
            3'b011: begin //LD
                load_data = shifted_data;
            end
            3'b100: begin //LBU
                load_data = {{(XLEN-8){1'b0}}, shifted_data[7:0]};
            end
            3'b101: begin //LHU
                load_data = {{(XLEN-16){1'b0}}, shifted_data[15:0]};
            end
            3'b110: begin //LWU
                load_data = {{(XLEN-32){1'b0}}, shifted_data[31:0]};
            end
            default: begin
                load_data = '0;
            end
        endcase
    end
endmodule
