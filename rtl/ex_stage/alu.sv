module alu#(
    parameter int XLEN = 64
    )(
    input logic [XLEN-1:0] operand_a,
    input logic [XLEN-1:0] operand_b,
    input ctrl_pkg:: alu_op_t alu_op,
    input logic word_op,
    output logic [XLEN-1:0] alu_result
    );
    import ctrl_pkg::*;
    localparam int WORD_W = 32;
    logic[XLEN-1:0] result;
    logic [WORD_W-1:0] word_result;
    logic [5:0] shamt;
    logic [4:0] word_shamt;
    always_comb begin
        result = '0;
        word_result = '0;
        shamt = operand_b[5:0];
        word_shamt = operand_b[4:0];
        //RV64I operations
        case(alu_op)
            ALU_ADD:
                result = operand_a + operand_b;
            ALU_SUB:
                result = operand_a - operand_b;
            ALU_SLL:
                result = operand_a << shamt;
            ALU_SLT:
                result = ($signed(operand_a)<$signed(operand_b))?{{(XLEN-1){1'b0}},1'b1}:'0;
            ALU_SLTU:
                result = (operand_a < operand_b)?{{(XLEN-1){1'b0}},1'b1}:'0;
            ALU_XOR:
                result = operand_a ^ operand_b;
            ALU_SRL:
                result = operand_a >> shamt;
            ALU_SRA:
                result = $signed(operand_a) >>> shamt;
            ALU_OR:
                result = operand_a | operand_b;
            ALU_AND:
                result = operand_a & operand_b;
            ALU_PASS_B:
                result = operand_b;
            default:
                result = '0;
        endcase
        //RV64I 32-bit word operations
        if(word_op) begin
            case(alu_op)
                ALU_ADD:
                    word_result = operand_a[31:0] + operand_b[31:0];
                ALU_SUB:
                    word_result = operand_a[31:0] - operand_b[31:0];
                ALU_SLL:
                    word_result = operand_a[31:0] << word_shamt;
                ALU_SRL:
                    word_result = operand_a[31:0] >> word_shamt;
                ALU_SRA:
                    word_result = $signed(operand_a[31:0]) >>> word_shamt;
                default:
                    word_result = '0;
            endcase
            alu_result = {{(XLEN - WORD_W){word_result[WORD_W - 1]}},word_result};
        end
        else begin
            alu_result = result;
        end
    end
endmodule
