module adder64(
    input logic [63:0] a,
    input logic [63:0] b,
    output logic [63:0] sum
    );
    always_comb begin
        sum = a + b;
    end
endmodule
