module regfile#(
    parameter int XLEN = 64,
    parameter int REG_COUNT = 32,
    parameter int REG_ADDR_W = 5
)(
    input logic clk,
    input logic rst,
    //Read port 1
    input logic [REG_ADDR_W-1:0] rs1,
    output logic [XLEN-1:0] rs1_data,
    //Read port 2
    input logic [REG_ADDR_W-1:0] rs2,
    output logic [XLEN-1:0] rs2_data,
    //Write port
    input logic rd_we,
    input logic [REG_ADDR_W-1:0] rd,
    input logic [XLEN-1:0] rd_data
    );
    logic [XLEN-1:0] registers [0:REG_COUNT -1];
    integer i;
    //Synchronous reset and write
    always_ff @(posedge clk) begin
        if(rst) begin
            for(i=0; i< REG_COUNT; i=i+1) begin
                registers[i] <= '0;
            end
        end
        else begin
            if(rd_we && (rd!='0))begin
                registers[rd] <= rd_data;
            end
        end
    end
    //Asynchronous Read Ports
    always_comb begin
        if(rs1 == '0)
            rs1_data = '0;
        else
            rs1_data = registers[rs1];
        if(rs2 == '0)
            rs2_data = '0;
        else
            rs2_data = registers[rs2];
    end
endmodule
