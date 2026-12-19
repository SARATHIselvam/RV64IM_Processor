module ea_gen #(
    parameter int XLEN = 64
) (
    //Forwarded base register value
    input logic [XLEN-1:0] rs1_data,
    //Sign-extended I-type or S-type immediate
    input  logic [XLEN-1:0] imm,
    //Effective byte address
    output logic [XLEN-1:0] effective_addr
);
    always_comb begin
        effective_addr = rs1_data + imm;
    end
endmodule
