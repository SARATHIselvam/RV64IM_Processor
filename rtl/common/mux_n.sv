module mux_n#(
    parameter int WIDTH = 64,
    parameter int N = 64,
    parameter int SEL_W = (N<=1)?1:$clog2(N)
)(
    input logic [N-1:0][WIDTH -1:0] in,
    input logic [SEL_W -1:0] sel,
    output logic [WIDTH-1:0] out
    );
    always_comb begin
        out = '0;
        if(sel < N) begin
            out = in[sel];
        end
    end
endmodule
