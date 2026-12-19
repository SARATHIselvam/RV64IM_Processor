package pipe_pkg;
    import rv64_pkg::*;
    import ctrl_pkg::*;

    //Pipeline configuration
    localparam int FETCH_EPOCH_W = 4;

    //Exception metadata
    typedef struct packed{
        logic valid;
        xlen_t cause;
        xlen_t tval;
    }exception_t;

    //IF/ID pipeline register
    typedef struct packed{
        logic valid;
        addr_t pc;
        instr_t inst;
        exception_t exc;
        logic       pred_taken;    // fetch-time prediction, checked in EX
        addr_t      pred_target;
    }if_id_t;

    //ID/EX Pipeine register
    typedef struct packed{
        logic valid;
        addr_t pc;
        instr_t inst;
        reg_idx_t rs1;
        reg_idx_t rs2;
        reg_idx_t rd;
        xlen_t rs1_val;
        xlen_t rs2_val;
        xlen_t imm;
        ctrl_t ctrl;
        logic[11:0] csr_addr;
        exception_t exc;
        logic       pred_taken;
        addr_t      pred_target;
    }id_ex_t;

    //EX/MEM pipeline register
    typedef struct packed{
        logic valid;
        addr_t pc;
        instr_t inst;
        reg_idx_t rd;
        ctrl_t ctrl;
        xlen_t ex_result;
        xlen_t pc_plus_4;
        xlen_t store_data;
        logic [2:0] mem_funct3;
        logic [11:0]csr_addr;
        xlen_t csr_old;
        xlen_t csr_new;
        logic csr_write_en;
        logic mem_txn_started;
        logic mem_txn_done;
        logic mem_txn_error;
        exception_t exc;
    }ex_mem_t;

    //MEM/WB pipeline register
    typedef struct packed {
        logic valid;
        logic is_mret;
        addr_t pc;
        instr_t inst;
        reg_idx_t rd;
        logic reg_write;
        wb_sel_t wb_sel;
        xlen_t ex_result;
        xlen_t load_data;
        xlen_t pc_plus_4;
        logic [11:0]csr_addr;
        xlen_t csr_old;
        xlen_t csr_new;
        logic csr_write_en;
        logic mem_txn_started;
        logic mem_txn_done;
        logic mem_txn_error;
        exception_t exc;
    }mem_wb_t;

endpackage:pipe_pkg
