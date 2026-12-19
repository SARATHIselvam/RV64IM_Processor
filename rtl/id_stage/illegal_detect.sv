module illegal_detect (
    input  rv64_pkg::instr_t         inst,
    input  rv64_pkg::decoded_instr_t decoded,
    output logic                     illegal
);
    import rv64_pkg::*;
    always_comb begin
        // Default: unsupported encoding.
        illegal = 1'b1;
        case (decoded.instr_class)
            // ------------------------------------------------
            // LOAD
            // ------------------------------------------------
            INST_LOAD: begin
                case (decoded.funct3)
                    FUNCT3_LB,
                    FUNCT3_LH,
                    FUNCT3_LW,
                    FUNCT3_LD,
                    FUNCT3_LBU,
                    FUNCT3_LHU,
                    FUNCT3_LWU:
                        illegal = 1'b0;
                    default:
                        illegal = 1'b1;
                endcase
            end
            // ------------------------------------------------
            // STORE
            // ------------------------------------------------
            INST_STORE: begin
                case (decoded.funct3)
                    FUNCT3_SB,
                    FUNCT3_SH,
                    FUNCT3_SW,
                    FUNCT3_SD:
                        illegal = 1'b0;
                    default:
                        illegal = 1'b1;
                endcase
            end
            // ------------------------------------------------
            // OP-IMM
            // ------------------------------------------------
            INST_OP_IMM: begin
                case (decoded.funct3)
                    FUNCT3_ADD_SUB,
                    FUNCT3_SLT,
                    FUNCT3_SLTU,
                    FUNCT3_XOR,
                    FUNCT3_OR,
                    FUNCT3_AND:
                        illegal = 1'b0;
                    // SLLI: imm[11:6] must be zero.
                    FUNCT3_SLL: begin
                        illegal = (inst[31:26] != 6'b000000);
                    end
                    // SRLI / SRAI
                    FUNCT3_SHIFT_R: begin
                        illegal = !(
                            (inst[31:26] == 6'b000000) ||
                            (inst[31:26] == 6'b010000)
                        );
                    end
                    default:
                        illegal = 1'b1;
                endcase
            end
            // ------------------------------------------------
            // OP
            // ------------------------------------------------
            INST_OP: begin
                case (decoded.funct7)
                    FUNCT7_BASE: begin
                        case (decoded.funct3)
                            FUNCT3_ADD_SUB,
                            FUNCT3_SLL,
                            FUNCT3_SLT,
                            FUNCT3_SLTU,
                            FUNCT3_XOR,
                            FUNCT3_SHIFT_R,
                            FUNCT3_OR,
                            FUNCT3_AND:
                                illegal = 1'b0;
                            default:
                                illegal = 1'b1;
                        endcase
                    end
                    FUNCT7_SUB_SRA: begin
                        case (decoded.funct3)
                            FUNCT3_ADD_SUB,
                            FUNCT3_SHIFT_R:
                                illegal = 1'b0;
                            default:
                                illegal = 1'b1;
                        endcase
                    end
                    FUNCT7_MULDIV: begin
                        case (decoded.funct3)
                            FUNCT3_MUL,
                            FUNCT3_MULH,
                            FUNCT3_MULHSU,
                            FUNCT3_MULHU,
                            FUNCT3_DIV,
                            FUNCT3_DIVU,
                            FUNCT3_REM,
                            FUNCT3_REMU:
                                illegal = 1'b0;
                            default:
                                illegal = 1'b1;
                        endcase
                    end
                    default:
                        illegal = 1'b1;
                endcase
            end
            // ------------------------------------------------
            // OP-IMM-32
            // ------------------------------------------------
            INST_OP_IMM_32: begin
                case (decoded.funct3)
                    // ADDIW
                    FUNCT3_ADD_SUB:
                        illegal = 1'b0;
                    // SLLIW: imm[11:5] must be zero.
                    FUNCT3_SLL: begin
                        illegal = (inst[31:25] != 7'b0000000);
                    end
                    // SRLIW / SRAIW
                    FUNCT3_SHIFT_R: begin
                        illegal = !(
                            (inst[31:25] == 7'b0000000) ||
                            (inst[31:25] == 7'b0100000)
                        );
                    end
                    default:
                        illegal = 1'b1;
                endcase
            end
            // ------------------------------------------------
            // OP-32
            // ------------------------------------------------
            INST_OP_32: begin
                case (decoded.funct7)
                    FUNCT7_BASE: begin
                        case (decoded.funct3)
                            FUNCT3_ADD_SUB,  // ADDW
                            FUNCT3_SLL,      // SLLW
                            FUNCT3_SHIFT_R:  // SRLW
                                illegal = 1'b0;
                            default:
                                illegal = 1'b1;
                        endcase
                    end
                    FUNCT7_SUB_SRA: begin
                        case (decoded.funct3)
                            FUNCT3_ADD_SUB,  // SUBW
                            FUNCT3_SHIFT_R:  // SRAW
                                illegal = 1'b0;
                            default:
                                illegal = 1'b1;
                        endcase
                    end
                    FUNCT7_MULDIV: begin
                        case (decoded.funct3)
                            FUNCT3_MUL,  // MULW
                            FUNCT3_DIV,  // DIVW
                            FUNCT3_DIVU, // DIVUW
                            FUNCT3_REM,  // REMW
                            FUNCT3_REMU: // REMUW
                                illegal = 1'b0;
                            default:
                                illegal = 1'b1;
                        endcase
                    end
                    default:
                        illegal = 1'b1;
                endcase
            end
            // ------------------------------------------------
            // LUI / AUIPC / JAL
            // ------------------------------------------------
            INST_LUI,
            INST_AUIPC,
            INST_JAL: begin
                illegal = 1'b0;
            end
            // ------------------------------------------------
            // JALR
            // ------------------------------------------------
            INST_JALR: begin
                illegal = (decoded.funct3 != FUNCT3_ADD_SUB);
            end
            // ------------------------------------------------
            // BRANCH
            // ------------------------------------------------
            INST_BRANCH: begin
                case (decoded.funct3)
                    FUNCT3_BEQ,
                    FUNCT3_BNE,
                    FUNCT3_BLT,
                    FUNCT3_BGE,
                    FUNCT3_BLTU,
                    FUNCT3_BGEU:
                        illegal = 1'b0;
                    default:
                        illegal = 1'b1;
                endcase
            end
            // ------------------------------------------------
            // MISC-MEM: FENCE / FENCE.I
            // ------------------------------------------------
            INST_MISC_MEM: begin
                case (decoded.funct3)
                    // FENCE
                    // fm must be zero for the supported base FENCE.
                    // rd and rs1 are ignored by base implementations.
                    FUNCT3_FENCE: begin
                        illegal = (inst[31:28] != 4'b0000);
                    end
                    // FENCE.I
                    // Reserved fields must be zero.
                    FUNCT3_FENCE_I: begin
                        illegal = !(
                            (decoded.rd == 5'd0) &&
                            (decoded.rs1 == 5'd0) &&
                            (inst[31:20] == 12'b0)
                        );
                    end
                    default:
                        illegal = 1'b1;
                endcase
            end
            // ------------------------------------------------
            // SYSTEM: ECALL / EBREAK / MRET / Zicsr
            // ------------------------------------------------
            INST_SYSTEM: begin
                case (decoded.funct3)
                    // Privileged instructions
                    FUNCT3_PRIV: begin
                        case (inst)
                            32'h0000_0073: // ECALL
                                illegal = 1'b0;
                            32'h0010_0073: // EBREAK
                                illegal = 1'b0;
                            32'h3020_0073: // MRET
                                illegal = 1'b0;
                            default:
                                illegal = 1'b1;
                        endcase
                    end
                    // CSR register forms
                    FUNCT3_CSRRW,
                    FUNCT3_CSRRS,
                    FUNCT3_CSRRC,
                    // CSR immediate forms
                    FUNCT3_CSRRWI,
                    FUNCT3_CSRRSI,
                    FUNCT3_CSRRCI:
                        illegal = 1'b0;
                    default:
                        illegal = 1'b1;
                endcase
            end
            // ------------------------------------------------
            // UNKNOWN / UNSUPPORTED
            // ------------------------------------------------
            default: begin
                illegal = 1'b1;
            end
        endcase
    end
endmodule
