module control_gen (
    input  rv64_pkg::decoded_instr_t decoded,
    output ctrl_pkg::ctrl_t ctrl
);
    import rv64_pkg::*;
    import ctrl_pkg::*;
    always_comb begin
        ctrl = CTRL_NOP;
        case (decoded.instr_class)
            //LOAD
            INST_LOAD: begin
                ctrl.reg_write = 1'b1;
                ctrl.uses_rs1 = 1'b1;
                ctrl.alu_op = ALU_ADD;
                ctrl.alu_src_a = ALU_A_RS1;
                ctrl.alu_src_b = ALU_B_IMM;
                ctrl.mem_op = MEM_LOAD;
                ctrl.wb_sel = WB_MEM_RESULT;
            end
            //STORE
            INST_STORE: begin
                ctrl.uses_rs1 = 1'b1;
                ctrl.uses_rs2 = 1'b1;
                ctrl.alu_op = ALU_ADD;
                ctrl.alu_src_a = ALU_A_RS1;
                ctrl.alu_src_b = ALU_B_IMM;
                ctrl.mem_op = MEM_STORE;
            end
            //OP-IMM
            INST_OP_IMM: begin
                ctrl.reg_write = 1'b1;
                ctrl.uses_rs1  = 1'b1;
                ctrl.alu_src_a = ALU_A_RS1;
                ctrl.alu_src_b = ALU_B_IMM;
                ctrl.wb_sel = WB_EX_RESULT;
                case (decoded.funct3)
                    FUNCT3_ADD_SUB: ctrl.alu_op = ALU_ADD;
                    FUNCT3_SLL: ctrl.alu_op = ALU_SLL;
                    FUNCT3_SLT: ctrl.alu_op = ALU_SLT;
                    FUNCT3_SLTU: ctrl.alu_op = ALU_SLTU;
                    FUNCT3_XOR: ctrl.alu_op = ALU_XOR;
                    FUNCT3_SHIFT_R: begin
                        if (decoded.funct7[5])
                            ctrl.alu_op = ALU_SRA;
                        else
                            ctrl.alu_op = ALU_SRL;
                    end
                    FUNCT3_OR:  ctrl.alu_op = ALU_OR;
                    FUNCT3_AND: ctrl.alu_op = ALU_AND;
                    default: ctrl.alu_op = ALU_NONE;
                endcase
            end
            // OP
            // RV64I REGISTER-REGISTER + M EXTENSION
            INST_OP: begin
                ctrl.reg_write = 1'b1;
                ctrl.uses_rs1 = 1'b1;
                ctrl.uses_rs2 = 1'b1;
                ctrl.alu_src_a = ALU_A_RS1;
                ctrl.alu_src_b = ALU_B_RS2;
                ctrl.wb_sel = WB_EX_RESULT;
                if (decoded.funct7 == FUNCT7_MULDIV) begin
                    case (decoded.funct3)
                        FUNCT3_MUL: ctrl.md_op = MD_MUL;
                        FUNCT3_MULH: ctrl.md_op = MD_MULH;
                        FUNCT3_MULHSU: ctrl.md_op = MD_MULHSU;
                        FUNCT3_MULHU: ctrl.md_op = MD_MULHU;
                        FUNCT3_DIV: ctrl.md_op = MD_DIV;
                        FUNCT3_DIVU: ctrl.md_op = MD_DIVU;
                        FUNCT3_REM: ctrl.md_op = MD_REM;
                        FUNCT3_REMU: ctrl.md_op = MD_REMU;
                        default: ctrl.md_op = MD_NONE;
                    endcase
                end
                else begin
                    case (decoded.funct3)
                        FUNCT3_ADD_SUB: begin
                            if (decoded.funct7 == FUNCT7_SUB_SRA)
                                ctrl.alu_op = ALU_SUB;
                            else
                                ctrl.alu_op = ALU_ADD;
                        end
                        FUNCT3_SLL: ctrl.alu_op = ALU_SLL;
                        FUNCT3_SLT: ctrl.alu_op = ALU_SLT;
                        FUNCT3_SLTU: ctrl.alu_op = ALU_SLTU;
                        FUNCT3_XOR: ctrl.alu_op = ALU_XOR;
                        FUNCT3_SHIFT_R: begin
                            if (decoded.funct7 == FUNCT7_SUB_SRA)
                                ctrl.alu_op = ALU_SRA;
                            else
                                ctrl.alu_op = ALU_SRL;
                        end
                        FUNCT3_OR: ctrl.alu_op = ALU_OR;
                        FUNCT3_AND: ctrl.alu_op = ALU_AND;
                        default: ctrl.alu_op = ALU_NONE;
                    endcase
                end
            end
            // OP-IMM-32
            // ADDIW, SLLIW, SRLIW, SRAIW
            INST_OP_IMM_32: begin
                ctrl.reg_write = 1'b1;
                ctrl.uses_rs1 = 1'b1;
                ctrl.word_op = 1'b1;
                ctrl.alu_src_a = ALU_A_RS1;
                ctrl.alu_src_b = ALU_B_IMM;
                ctrl.wb_sel = WB_EX_RESULT;
                case (decoded.funct3)
                    FUNCT3_ADD_SUB:
                        ctrl.alu_op = ALU_ADD;
                    FUNCT3_SLL:
                        ctrl.alu_op = ALU_SLL;
                    FUNCT3_SHIFT_R: begin
                        if (decoded.funct7[5])
                            ctrl.alu_op = ALU_SRA;
                        else
                            ctrl.alu_op = ALU_SRL;
                    end
                    default: ctrl.alu_op = ALU_NONE;
                endcase
            end
            // OP-32
            // RV64I WORD + M WORD OPERATIONS
            INST_OP_32: begin
                ctrl.reg_write = 1'b1;
                ctrl.uses_rs1 = 1'b1;
                ctrl.uses_rs2 = 1'b1;
                ctrl.word_op = 1'b1;
                ctrl.alu_src_a = ALU_A_RS1;
                ctrl.alu_src_b = ALU_B_RS2;
                ctrl.wb_sel = WB_EX_RESULT;
                if (decoded.funct7 == FUNCT7_MULDIV) begin
                    case (decoded.funct3)
                        FUNCT3_MUL: ctrl.md_op = MD_MUL;
                        FUNCT3_DIV: ctrl.md_op = MD_DIV;
                        FUNCT3_DIVU: ctrl.md_op = MD_DIVU;
                        FUNCT3_REM: ctrl.md_op = MD_REM;
                        FUNCT3_REMU: ctrl.md_op = MD_REMU;
                        default: ctrl.md_op = MD_NONE;
                    endcase
                end
                else begin
                    case (decoded.funct3)
                        FUNCT3_ADD_SUB: begin
                            if (decoded.funct7 == FUNCT7_SUB_SRA)
                                ctrl.alu_op = ALU_SUB;
                            else
                                ctrl.alu_op = ALU_ADD;
                        end
                        FUNCT3_SLL:
                            ctrl.alu_op = ALU_SLL;
                        FUNCT3_SHIFT_R: begin
                            if (decoded.funct7 == FUNCT7_SUB_SRA)
                                ctrl.alu_op = ALU_SRA;
                            else
                                ctrl.alu_op = ALU_SRL;
                        end
                        default: ctrl.alu_op = ALU_NONE;
                    endcase
                end
            end
            // LUI
            INST_LUI: begin
                ctrl.reg_write = 1'b1;
                // ALU_PASS_B must bypass operand A.
                ctrl.alu_op = ALU_PASS_B;
                ctrl.alu_src_b = ALU_B_IMM;
                ctrl.wb_sel = WB_EX_RESULT;
            end
            // AUIPC
            INST_AUIPC: begin
                ctrl.reg_write = 1'b1;
                ctrl.alu_op = ALU_ADD;
                ctrl.alu_src_a = ALU_A_PC;
                ctrl.alu_src_b = ALU_B_IMM;
                ctrl.wb_sel = WB_EX_RESULT;
            end
            // JAL
            INST_JAL: begin
                ctrl.reg_write = 1'b1;
                ctrl.is_jal  = 1'b1;
                ctrl.wb_sel  = WB_PC_PLUS_4;
            end
            // JALR
            INST_JALR: begin
                ctrl.reg_write = 1'b1;
                ctrl.uses_rs1  = 1'b1;
                ctrl.is_jalr   = 1'b1;
                ctrl.wb_sel    = WB_PC_PLUS_4;
            end
            // BRANCH
            INST_BRANCH: begin
                ctrl.uses_rs1 = 1'b1;
                ctrl.uses_rs2 = 1'b1;
                case (decoded.funct3)
                    FUNCT3_BEQ: ctrl.branch_op = BR_EQ;
                    FUNCT3_BNE: ctrl.branch_op = BR_NE;
                    FUNCT3_BLT: ctrl.branch_op = BR_LT;
                    FUNCT3_BGE: ctrl.branch_op = BR_GE;
                    FUNCT3_BLTU: ctrl.branch_op = BR_LTU;
                    FUNCT3_BGEU: ctrl.branch_op = BR_GEU;
                    default: ctrl.branch_op = BR_NONE;
                endcase
            end
            // MISC-MEM
            // FENCE and FENCE.I
            INST_MISC_MEM: begin
                case (decoded.funct3)
                    FUNCT3_FENCE:
                        ctrl.is_fence = 1'b1;
                    FUNCT3_FENCE_I:
                        ctrl.is_fence_i = 1'b1;
                    default: begin
                        ctrl.is_fence = 1'b0;
                        ctrl.is_fence_i = 1'b0;
                    end
                endcase
            end
            // SYSTEM
            // Zicsr and MRET
            INST_SYSTEM: begin
                case (decoded.funct3)
                    // CSRRW / CSRRWI
                    FUNCT3_CSRRW,
                    FUNCT3_CSRRWI: begin
                        ctrl.csr_enable = 1'b1;
                        ctrl.csr_op = CSR_WRITE;
                        ctrl.csr_use_imm = (decoded.funct3 == FUNCT3_CSRRWI);
                        ctrl.uses_rs1 = (decoded.funct3 == FUNCT3_CSRRW);
                        // CSRRW[I] always writes the CSR.
                        ctrl.csr_write_enable = 1'b1;
                        // CSRRW[I] suppresses CSR read when rd=x0.
                        ctrl.csr_read_enable = (decoded.rd != 5'd0);
                        // GPR destination write is unnecessary for rd=x0.
                        ctrl.reg_write = (decoded.rd != 5'd0);
                        ctrl.wb_sel = WB_CSR_OLD;
                    end
                    // CSRRS / CSRRSI
                    FUNCT3_CSRRS,
                    FUNCT3_CSRRSI: begin
                        ctrl.csr_enable = 1'b1;
                        ctrl.csr_op = CSR_SET;
                        ctrl.csr_use_imm =
                            (decoded.funct3 == FUNCT3_CSRRSI);
                        ctrl.uses_rs1 =
                            (decoded.funct3 == FUNCT3_CSRRS);
                        // CSRRS[I] always reads the old CSR value.
                        ctrl.csr_read_enable = 1'b1;
                        // A zero source suppresses the CSR write.
                        // For immediate forms, decoded.rs1 contains zimm.
                        ctrl.csr_write_enable = (decoded.rs1 != 5'd0);
                        ctrl.reg_write = (decoded.rd != 5'd0);
                        ctrl.wb_sel = WB_CSR_OLD;
                    end
                    // CSRRC / CSRRCI
                    FUNCT3_CSRRC,
                    FUNCT3_CSRRCI: begin
                        ctrl.csr_enable = 1'b1;
                        ctrl.csr_op = CSR_CLEAR;
                        ctrl.csr_use_imm =
                            (decoded.funct3 == FUNCT3_CSRRCI);
                        ctrl.uses_rs1 =
                            (decoded.funct3 == FUNCT3_CSRRC);
                        // CSRRC[I] always reads the old CSR value.
                        ctrl.csr_read_enable = 1'b1;
                        // A zero source suppresses the CSR write.
                        // For immediate forms, decoded.rs1 contains zimm.
                        ctrl.csr_write_enable = (decoded.rs1 != 5'd0);
                        ctrl.reg_write = (decoded.rd != 5'd0);
                        ctrl.wb_sel = WB_CSR_OLD;
                    end
                    // MRET
                    FUNCT3_PRIV: begin
                        if ((decoded.rd     == 5'd0) &&
                            (decoded.rs1    == 5'd0) &&
                            (decoded.rs2    == 5'd2) &&
                            (decoded.funct7 == 7'b0011000)) begin
                            ctrl.is_mret = 1'b1;
                        end
                    end
                    // ECALL / EBREAK:
                    // No ordinary execution controls.
                    // Exception detection handles them.
                    default: begin
                        ctrl = CTRL_NOP;
                    end
                endcase
            end
            // UNKNOWN
            default: begin
                ctrl = CTRL_NOP;
            end
        endcase
    end
endmodule
