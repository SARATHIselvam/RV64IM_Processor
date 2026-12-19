module sext_zext #(
    parameter int IN_W  = 32,
    parameter int OUT_W = 64
) (
    input  logic [IN_W-1:0] in,
    input  logic sign_ext,
    output logic [OUT_W-1:0] out
);
    always_comb begin
        if (sign_ext) begin
            out = {{(OUT_W-IN_W){in[IN_W-1]}}, in};
        end
        else begin
            out = {{(OUT_W-IN_W){1'b0}}, in};
        end
    end
endmodule
