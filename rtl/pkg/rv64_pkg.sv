package rv64_pkg;

    //Architectural widths

    localparam int unsigned XLEN = 64;
    localparam int unsigned ILEN = 32;
    localparam int unsigned REG_COUNT = 32;
    localparam int unsigned REG_ADDR_W = 5;
    localparam int unsigned OPCODE_W = 7;
    localparam int unsigned FUNCT7_W = 7;
    localparam int unsigned FUNCT3_W = 3;

    //Aliases for the common architectural types

    typedef logic [XLEN -1:0] xlen_t;
    typedef logic [ILEN -1:0] instr_t;
    typedef logic [REG_ADDR_W -1:0] reg_idx_t;
    typedef logic [XLEN -1:0] addr_t;
    typedef logic [OPCODE_W -1:0] opcode_t;
    typedef logic [FUNCT3_W -1:0] funct3_t;
    typedef logic [FUNCT7_W -1:0] funct7_t;

    //Instruction field positions

    localparam int unsigned OPCODE_MSB = 6;
    localparam int unsigned OPCODE_LSB = 0;
    localparam int unsigned RD_MSB = 11;
    localparam int unsigned RD_LSB = 7;
    localparam int unsigned FUNCT3_MSB = 14;
    localparam int unsigned FUNCT3_LSB = 12;
    localparam int unsigned RS1_MSB = 19;
    localparam int unsigned RS1_LSB = 15;
    localparam int unsigned RS2_MSB = 24;
    localparam int unsigned RS2_LSB = 20;
    localparam int unsigned FUNCT7_MSB = 31;
    localparam int unsigned FUNCT7_LSB = 25;

    //Opcode definitions

    localparam opcode_t OPCODE_LOAD = 7'b0000011;
    localparam opcode_t OPCODE_MISC_MEM = 7'b0001111;
    localparam opcode_t OPCODE_OP_IMM = 7'b0010011;
    localparam opcode_t OPCODE_OP_AUIPC = 7'b0010111;
    localparam opcode_t OPCODE_STORE = 7'b0100011;
    localparam opcode_t OPCODE_OP = 7'b0110011;
    localparam opcode_t OPCODE_LUI = 7'b0110111;
    localparam opcode_t OPCODE_BRANCH = 7'b1100011;
    localparam opcode_t OPCODE_JALR = 7'b1100111;
    localparam opcode_t OPCODE_JAL = 7'b1101111;
    localparam opcode_t OPCODE_SYSTEM = 7'b1110011;
    localparam opcode_t OPCODE_OP_IMM_32 = 7'b0011011;
    localparam opcode_t OPCODE_OP_32 = 7'b0111011;

    // DECODED INSTRUCTION CLASSIFICATION
    typedef enum logic [3:0] {
        INST_UNKNOWN,
        INST_LOAD,
        INST_STORE,
        INST_OP_IMM,
        INST_OP,
        INST_OP_IMM_32,
        INST_OP_32,
        INST_LUI,
        INST_AUIPC,
        INST_JAL,
        INST_JALR,
        INST_BRANCH,
        INST_MISC_MEM,
        INST_SYSTEM
    } instr_class_t;

    // DECODED INSTRUCTION STRUCTURE
    typedef struct packed {
        opcode_t       opcode;
        reg_idx_t      rd;
        reg_idx_t      rs1;
        reg_idx_t      rs2;
        funct3_t       funct3;
        funct7_t       funct7;
        logic [11:0]   csr_addr;

        instr_class_t  instr_class;
    } decoded_instr_t;

    //funct3 definitions

    localparam funct3_t FUNCT3_ADD_SUB = 3'b000;
    localparam funct3_t FUNCT3_SLL = 3'b001;
    localparam funct3_t FUNCT3_SLT = 3'b010;
    localparam funct3_t FUNCT3_SLTU = 3'b011;
    localparam funct3_t FUNCT3_XOR = 3'b100;
    localparam funct3_t FUNCT3_SHIFT_R = 3'b101;
    localparam funct3_t FUNCT3_OR = 3'b110;
    localparam funct3_t FUNCT3_AND =3'b111;

    //Load funct3 values

    localparam funct3_t FUNCT3_LB = 3'b000;
    localparam funct3_t FUNCT3_LH = 3'b001;
    localparam funct3_t FUNCT3_LW = 3'b010;
    localparam funct3_t FUNCT3_LD = 3'b011;
    localparam funct3_t FUNCT3_LBU = 3'b100;
    localparam funct3_t FUNCT3_LHU = 3'b101;
    localparam funct3_t FUNCT3_LWU = 3'b110;

    //Store funct3 values

    localparam funct3_t FUNCT3_SB = 3'b000;
    localparam funct3_t FUNCT3_SH = 3'b001;
    localparam funct3_t FUNCT3_SW = 3'b010;
    localparam funct3_t FUNCT3_SD = 3'b011;

    //Branch funct3 values

    localparam funct3_t FUNCT3_BEQ = 3'b000;
    localparam funct3_t FUNCT3_BNE = 3'b001;
    localparam funct3_t FUNCT3_BLT = 3'b100;
    localparam funct3_t FUNCT3_BGE = 3'b101;
    localparam funct3_t FUNCT3_BLTU = 3'b110;
    localparam funct3_t FUNCT3_BGEU = 3'b111;

    //FENCE instructions
    //FENCE from Base ISA
    //FENCE.I from Zifencei

    localparam funct3_t FUNCT3_FENCE = 3'b000;
    localparam funct3_t FUNCT3_FENCE_I = 3'b001;

    //funct7 definitions

    localparam funct7_t FUNCT7_BASE = 7'b0000000;
    localparam funct7_t FUNCT7_SUB_SRA = 7'b0100000;
    localparam funct7_t FUNCT7_MULDIV = 7'b0000001;

    //M extension funct3 definitions

    localparam funct3_t FUNCT3_MUL = 3'b000;
    localparam funct3_t FUNCT3_MULH = 3'b001;
    localparam funct3_t FUNCT3_MULHSU = 3'b010;
    localparam funct3_t FUNCT3_MULHU = 3'b011;
    localparam funct3_t FUNCT3_DIV = 3'b100;
    localparam funct3_t FUNCT3_DIVU= 3'b101;
    localparam funct3_t FUNCT3_REM = 3'b110;
    localparam funct3_t FUNCT3_REMU = 3'b111;

    //System/ ZICSR Funct3 operations

    localparam funct3_t FUNCT3_PRIV = 3'b000;
    localparam funct3_t FUNCT3_CSRRW = 3'b001;
    localparam funct3_t FUNCT3_CSRRS = 3'b010;
    localparam funct3_t FUNCT3_CSRRC = 3'b011;
    localparam funct3_t FUNCT3_CSRRWI = 3'b101;
    localparam funct3_t FUNCT3_CSRRSI = 3'b110;
    localparam funct3_t FUNCT3_CSRRCI = 3'b111;

    //Instruction field extraction helpers

    function automatic opcode_t get_opcode(input instr_t inst);
        return inst[OPCODE_MSB:OPCODE_LSB];
    endfunction

    function automatic reg_idx_t get_rd(input instr_t inst);
        return inst[RD_MSB:RD_LSB];
    endfunction

    function automatic funct3_t get_funct3(input instr_t inst);
        return inst[FUNCT3_MSB:FUNCT3_LSB];
    endfunction

    function automatic reg_idx_t get_rs1(input instr_t inst);
        return inst[RS1_MSB:RS1_LSB];
    endfunction

    function automatic reg_idx_t get_rs2(input instr_t inst);
        return inst[RS2_MSB:RS2_LSB];
    endfunction

    function automatic funct7_t get_funct7(input instr_t inst);
        return inst[FUNCT7_MSB:FUNCT7_LSB];
    endfunction

    //CSR address field: Instruction[31:20]
    function automatic logic[11:0] get_csr_addr(input instr_t inst);
        return inst[31:20];
    endfunction

    //IMMEDIATE GENERATION HELPERS

    //I - type: loads, OP-IMM, JALR
    function automatic xlen_t get_imm_i(input instr_t inst);
        return {{52{inst[31]}},inst[31:20]};
    endfunction

    //S - type: stores
    function automatic xlen_t get_imm_s(input instr_t inst);
        return{{52{inst[31]}},inst[31:25],inst[11:7]};
    endfunction

    //B-type: Conditional branches
    function automatic xlen_t get_imm_b(input instr_t inst);
        return {{51{inst[31]}},inst[31],inst[7],inst[30:25],inst[11:8],1'b0};
    endfunction

    //U-type: LUI and AUIPC
    function automatic xlen_t get_imm_u(input instr_t inst);
        return{{32{inst[31]}}, inst[31:12], 12'b0};
    endfunction

    //J-type: JAL
    function automatic xlen_t get_imm_j(input instr_t inst);
        return{{43{inst[31]}},inst[31],inst[19:12], inst[20], inst[30:21], 1'b0};
    endfunction

    //SHIFT AMOUNT HELPERS

    //RV64 register/immediate shift amount: 6 bits
    function automatic logic[5:0] get_shamt(input instr_t inst);
        return inst[25:20];
    endfunction

    //RV64 word operation shift amount: 5 bits
    function automatic logic[4:0] get_shamt_w(input instr_t inst);
        return inst[24:20];
    endfunction

endpackage: rv64_pkg
