module imm_gen(
    input rv64_pkg::instr_t inst,
    input rv64_pkg::instr_class_t instr_class,
    output rv64_pkg::xlen_t imm
    );
    import rv64_pkg::*;
    always_comb begin
        imm = '0;
        case(instr_class)
            //I-TYPE
            INST_LOAD,
            INST_OP_IMM,
            INST_OP_IMM_32,
            INST_JALR: begin
                imm = get_imm_i(inst);
            end
            //S-TYPE
            INST_STORE:begin
                imm = get_imm_s(inst);
            end
            //B-Type
            INST_BRANCH: begin
                imm = get_imm_b(inst);
            end
            //U-Type
            INST_LUI,
            INST_AUIPC: begin
                imm = get_imm_u(inst);
            end
            //J-Type
            INST_JAL: begin
                imm = get_imm_j(inst);
            end
            default: begin
                imm = '0;
            end
        endcase
    end
endmodule
