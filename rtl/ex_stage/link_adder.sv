module link_adder #(
    parameter int XLEN = 64
) (
    // Current instruction PC
    input  logic [XLEN-1:0] pc,
    // Return address
    output logic [XLEN-1:0] link_address
);
    always_comb begin
        link_address = pc + XLEN'(4);
    end
endmodule
