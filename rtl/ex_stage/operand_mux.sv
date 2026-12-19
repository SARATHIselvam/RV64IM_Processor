module operand_mux #(
    parameter int XLEN = 64
    )(
        //Forwarded register operands
        input logic [XLEN-1:0] rs1_data,
        input logic [XLEN-1:0] rs2_data,
        //Imm and program counter
        input logic [XLEN-1:0] imm,
        input logic [XLEN-1:0] pc,
        //Operand selection controls
        input ctrl_pkg::alu_src_a_t alu_src_a,
        input ctrl_pkg::alu_src_b_t alu_src_b,
        //Selected ALU operands
        output logic [XLEN-1:0] operand_a,
        output logic [XLEN-1:0] operand_b
    );
    import ctrl_pkg::*;
    always_comb begin
        //Default values
        operand_a = '0;
        operand_b = '0;
        //Operand A selection
        case (alu_src_a)
            ALU_A_RS1: operand_a = rs1_data;
            ALU_A_PC:  operand_a = pc;
            default:   operand_a = '0;
        endcase
        //Operand B selection
        case (alu_src_b)
            ALU_B_RS2: operand_b = rs2_data;
            ALU_B_IMM: operand_b = imm;
            default:   operand_b = '0;
        endcase
    end
endmodule
