module instr_decoder (
    input  rv64_pkg::instr_t inst,
    output rv64_pkg::decoded_instr_t decoded
);
    import rv64_pkg::*;
    always_comb begin
        decoded = '0;
        decoded.instr_class = INST_UNKNOWN;
        decoded.opcode = get_opcode(inst);
        decoded.rd = get_rd(inst);
        decoded.rs1 = get_rs1(inst);
        decoded.rs2 = get_rs2(inst);
        decoded.funct3 = get_funct3(inst);
        decoded.funct7 = get_funct7(inst);
        decoded.csr_addr = get_csr_addr(inst);
        case (decoded.opcode)
            OPCODE_LOAD:
                decoded.instr_class = INST_LOAD;
            OPCODE_STORE:
                decoded.instr_class = INST_STORE;
            OPCODE_OP_IMM:
                decoded.instr_class = INST_OP_IMM;
            OPCODE_OP:
                decoded.instr_class = INST_OP;
            OPCODE_OP_IMM_32:
                decoded.instr_class = INST_OP_IMM_32;
            OPCODE_OP_32:
                decoded.instr_class = INST_OP_32;
            OPCODE_LUI:
                decoded.instr_class = INST_LUI;
            OPCODE_OP_AUIPC:
                decoded.instr_class = INST_AUIPC;
            OPCODE_JAL:
                decoded.instr_class = INST_JAL;
            OPCODE_JALR:
                decoded.instr_class = INST_JALR;
            OPCODE_BRANCH:
                decoded.instr_class = INST_BRANCH;
            OPCODE_MISC_MEM:
                decoded.instr_class = INST_MISC_MEM;
            OPCODE_SYSTEM:
                decoded.instr_class = INST_SYSTEM;
            default:
                decoded.instr_class = INST_UNKNOWN;
        endcase
    end
endmodule
