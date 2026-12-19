module branch_cmp #(
    parameter int XLEN = 64
    )(
   input logic [XLEN-1:0] rs1_data,
   input logic [XLEN-1:0] rs2_data,
   output logic eq,
   output logic lt,
   output logic ltu
    );
    always_comb begin
        eq = (rs1_data == rs2_data);
        lt = ($signed(rs1_data) < $signed(rs2_data));
        ltu = (rs1_data < rs2_data);
    end
endmodule
