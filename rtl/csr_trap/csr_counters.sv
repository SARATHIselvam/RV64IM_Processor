module csr_counters (
    input  logic clk,
    input  logic rst,
    //Counter read interface from the CSR register file
    input logic counter_read_enable,
    input csr_pkg::csr_addr_t counter_read_addr,
    output logic [63:0] counter_read_data,
    //Counter write interface from the CSR reg file
    input logic counter_write_enable,
    input csr_pkg::csr_addr_t counter_write_addr,
    input logic [63:0] counter_write_data,
    //from retire unit
    input  logic retire_valid
);
    import csr_pkg::*;
    logic [63:0] mcycle_q;
    logic [63:0] minstret_q;
    //Counter read MUX
    always_comb begin
        counter_read_data = 64'b0;
        if (counter_read_enable) begin
            case (counter_read_addr)
                //Machine cycle counter
                CSR_MCYCLE:
                    counter_read_data = mcycle_q;
                //Read-only cycle alias
                CSR_CYCLE:
                    counter_read_data = mcycle_q;
                //Machine retired instruction counter
                CSR_MINSTRET:
                    counter_read_data = minstret_q;
                // Read-only instret alias
                CSR_INSTRET:
                    counter_read_data = minstret_q;
                default:
                    counter_read_data = 64'b0;
            endcase
        end
    end
    //Counter update logic
    always_ff @(posedge clk) begin
        if (rst) begin
            mcycle_q <= 64'b0;
            minstret_q <= 64'b0;
        end
        else begin
            if (counter_write_enable && counter_write_addr == CSR_MCYCLE) begin
                mcycle_q <= counter_write_data;
            end
            else begin
                mcycle_q <= mcycle_q + 64'd1;
            end
            if (counter_write_enable && counter_write_addr == CSR_MINSTRET) begin
                minstret_q <= counter_write_data;
            end
            else if (retire_valid) begin
                minstret_q <= minstret_q + 64'd1;
            end
        end
    end
endmodule
