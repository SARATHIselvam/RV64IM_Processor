package ctrl_pkg;

    //ALU operation enumeration
    typedef enum logic [3:0]{
        ALU_NONE = 4'b0000,
        ALU_ADD = 4'b0001,
        ALU_SUB = 4'b0010,
        ALU_SLL = 4'b0011,
        ALU_SLT = 4'b0100,
        ALU_SLTU = 4'b0101,
        ALU_XOR = 4'b0110,
        ALU_SRL = 4'b0111,
        ALU_SRA = 4'b1000,
        ALU_OR = 4'b1001,
        ALU_AND = 4'b1010,
        ALU_PASS_B = 4'b1011

    }alu_op_t;

    //MUL/DIV operation enumeration
    typedef enum logic [3:0]{
        MD_NONE = 4'b0000,
        MD_MUL = 4'b0001,
        MD_MULH = 4'b0010,
        MD_MULHSU = 4'b0011,
        MD_MULHU = 4'b0100,

        MD_DIV = 4'b0101,
        MD_DIVU = 4'b0110,
        MD_REM = 4'b0111,
        MD_REMU = 4'b1000

    }md_op_t;

    //Branch operation enumeration
    typedef enum logic [2:0] {
        BR_NONE = 3'b000,
        BR_EQ = 3'b001,
        BR_NE = 3'b010,
        BR_LT = 3'b011,
        BR_GE = 3'b100,
        BR_LTU = 3'b101,
        BR_GEU = 3'b110
    } branch_op_t;

    //Memory operation enumeration
    typedef enum logic [1:0]{
        MEM_NONE = 2'b00,
        MEM_LOAD = 2'b01,
        MEM_STORE = 2'b10
    }mem_op_t;

    //Write Back source enumeration
    typedef enum logic [2:0]{
        WB_NONE = 3'b000,
        WB_EX_RESULT = 3'b001,
        WB_MEM_RESULT = 3'b010,
        WB_PC_PLUS_4 = 3'b011,
        WB_CSR_OLD = 3'b100
    }wb_sel_t;

    //ALU Operand-A source enumeration
    typedef enum logic [1:0]{
        ALU_A_RS1 = 2'b00,
        ALU_A_PC = 2'b01
    }alu_src_a_t;

    //ALU Operand-B source enumeration
    typedef enum logic [1:0]{
        ALU_B_RS2 = 2'b00,
        ALU_B_IMM = 2'b01
    }alu_src_b_t;

    //FWD-MUX
    typedef enum logic [1:0] {
        FWD_RF = 2'b00,
        FWD_EX_MEM = 2'b01,
        FWD_MEM_WB = 2'b10,
        FWD_INVALID = 2'b11
    } fwd_sel_t;

    typedef enum logic [1:0]{
        CSR_NONE = 2'b00,
        CSR_WRITE = 2'b01,
        CSR_SET = 2'b10,
        CSR_CLEAR = 2'b11
    }csr_op_t;

    typedef enum logic [3:0] {
    EVT_RESET,
    EVT_TRAP,
    EVT_EX_REDIRECT,
    EVT_MEM_BLOCK,
    EVT_MD_STALL,
    EVT_EX_OPERAND_STALL,
    EVT_DECODE_HAZARD,
    EVT_NORMAL
    } pipeline_event_t;


    typedef enum logic [2:0] {
        PC_PLUS_4 = 3'b000,
        PC_BRANCH = 3'b001,
        PC_JAL    = 3'b010,
        PC_JALR   = 3'b011,
        PC_TRAP   = 3'b100,
        PC_MRET   = 3'b101
    } pc_sel_t;


    //Instruction Control Bundle
    typedef struct packed {
        logic reg_write;
        //Source register usage used by RAW and Hazard detecting logic
        logic uses_rs1;
        logic uses_rs2;
        //ALU control
        alu_op_t alu_op;
        alu_src_a_t alu_src_a;
        alu_src_b_t alu_src_b;
        //Word operation control
        logic word_op;
        //MUL/DIV control
        md_op_t md_op;
        //Branch and jump control
        branch_op_t branch_op;
        logic is_jal;
        logic is_jalr;
        //Memory control
        mem_op_t mem_op;
        //Write Back control
        wb_sel_t wb_sel;
        //CSR control
        logic csr_enable;
        csr_op_t csr_op;
        logic csr_use_imm;
        logic csr_read_enable;
        logic csr_write_enable;
        //System or synchronization control
        logic is_fence;
        logic is_fence_i;
        logic is_mret;
    }ctrl_t;

    localparam ctrl_t CTRL_NOP = '0;

endpackage: ctrl_pkg
