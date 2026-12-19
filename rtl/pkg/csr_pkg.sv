package csr_pkg;

    localparam int CSR_ADDR_W = 12;
    typedef logic [CSR_ADDR_W-1:0] csr_addr_t;
    typedef logic [63:0] csr_data_t;
    typedef logic [63:0] cause_t;

    //Machine information CSRs

    localparam csr_addr_t CSR_MVENDORID = 12'hF11;//Machine Vendor ID
    localparam csr_addr_t CSR_MARCHID = 12'hF12;//Machine architecture ID
    localparam csr_addr_t CSR_MIMPID = 12'hF13;//MAchine Implementation ID
    localparam csr_addr_t CSR_MHARTID = 12'hF14;//Machine Hardware thread ID

    //Machine Trap-SETUP CSRs

    localparam csr_addr_t CSR_MSTATUS = 12'h300;//Machine Status register
    localparam csr_addr_t CSR_MISA = 12'h301;//Machine ISA register
    localparam csr_addr_t CSR_MIE = 12'h304;//Machine Interrupt Enable register
    localparam csr_addr_t CSR_MTVEC = 12'h305;//Machine Trap Vector Base

    //Machine Trap Handling CSRs
    localparam csr_addr_t CSR_MSCRATCH = 12'h340;//Temporary storage for machine mode software
    localparam csr_addr_t CSR_MEPC = 12'h341;//stores the PC to resume
    localparam csr_addr_t CSR_MCAUSE = 12'h342;//why the trap occurred
    localparam csr_addr_t CSR_MTVAL = 12'h343;//Provides supplementary instructions about certain exceptions, such as faulting address
    localparam csr_addr_t CSR_MIP = 12'h344;//Machine interrupt pending

    //Machine counter CSRs
    localparam csr_addr_t CSR_MCYCLE = 12'hB00;
    localparam csr_addr_t CSR_MINSTRET = 12'hB02;
    //user level read only counter aliases
    localparam csr_addr_t CSR_CYCLE     = 12'hC00;
    localparam csr_addr_t CSR_INSTRET   = 12'hC02;

    //MSTATUS FIELD POSITIONS
    localparam int MSTATUS_MIE_BIT = 3;//machine interrupt enable
    localparam int MSTATUS_MPIE_BIT = 7;//machine previous interrupt enable

    localparam int MSTATUS_MPP_LSB = 11;//machine previous previlege
    localparam int MSTATUS_MPP_MSB = 12;

    localparam logic [1:0] MSTATUS_MPP_U = 2'b00;//user mode
    localparam logic [1:0] MSTATUS_MPP_S = 2'b01;//supervisor mode
    localparam logic [1:0] MSTATUS_MPP_M = 2'b11;//machine mode

    localparam logic MSTATUS_INT_DISABLE = 1'b0;
    localparam logic MSTATUS_INT_ENABLE  = 1'b1;

    //MIE/MIP interrupt field positions
    localparam int IRQ_MSIE_BIT = 3;//Machine software interrrupt enable
    localparam int IRQ_MTIE_BIT = 7;//Machine Timer Interrupt Enable
    localparam int IRQ_MEIE_BIT = 11;// Machine External Interrupt Enable

    //MCAUSE FIELD Positions
    localparam int MCAUSE_INTERRUPT_BIT = 63;
    localparam int MCAUSE_CODE_LSB = 0;
    localparam int MCAUSE_CODE_MSB = 62;

    localparam logic MCAUSE_EXCEPTION = 1'b0;
    localparam logic MCAUSE_INTERRUPT = 1'b1;


    //mtvec field definitions
    localparam int MTVEC_MODE_LSB = 0;
    localparam int MTVEC_MODE_MSB = 1;

    localparam logic [1:0] MTVEC_MODE_DIRECT = 2'b00;
    localparam logic [1:0] MTVEC_MODE_VECTORED = 2'b01;

    //MISA Field positions
    localparam int MISA_MXL_LSB = 62;
    localparam int MISA_MXL_MSB = 63;
    localparam logic [1:0] MISA_MXL_RV64 = 2'b10;

    localparam int MISA_EXT_I_BIT = 8;
    localparam int MISA_EXT_M_BIT = 12;

    //Architectural Exception code
    localparam cause_t CAUSE_INSTR_ADDR_MISALIGNED = 64'd0;
    localparam cause_t CAUSE_INSTR_ACCESS_FAULT = 64'd1;
    localparam cause_t CAUSE_ILLEGAL_INSTRUCTION = 64'd2;
    localparam cause_t CAUSE_BREAKPOINT = 64'd3;
    localparam cause_t CAUSE_LOAD_ADDR_MISALIGNED = 64'd4;
    localparam cause_t CAUSE_LOAD_ACCESS_FAULT = 64'd5;
    localparam cause_t CAUSE_STORE_ADDR_MISALIGNED = 64'd6;
    localparam cause_t CAUSE_STORE_ACCESS_FAULT = 64'd7;
    localparam cause_t CAUSE_ECALL_FROM_M_MODE = 64'd11;

    //architectural interrupt cause codes
    localparam cause_t CAUSE_M_SOFTWARE_INTERRUPT = 64'd3;
    localparam cause_t CAUSE_M_TIMER_INTERRUPT    = 64'd7;
    localparam cause_t CAUSE_M_EXTERNAL_INTERRUPT = 64'd11;

    //MCAUSE encoding helpers
    localparam csr_data_t MCAUSE_INTERRUPT_MASK = 64'h8000000000000000;
    localparam csr_data_t MCAUSE_CODE_MASK = 64'h7FFFFFFFFFFFFFFF;

    //MISA reset value
    localparam logic [63:0] MISA_RESET_VALUE = 64'h8000000000001100;//RV64IM: MXL = 2'b10, I = 1, M =1, Zicsr and Zifencei doesnt have dedicated MISA extension bits

    //Default Reset constants
    localparam csr_data_t MSTATUS_RESET_VALUE = 64'h0000000000001800; //Machine mode only implementation, MPP = 2'b11, MIE = 0, MPIE = 0
    localparam csr_data_t MIE_RESET_VALUE =  64'h0;
    localparam csr_data_t MSCRATCH_RESET_VALUE = 64'h0;
    localparam csr_data_t MCAUSE_RESET_VALUE = 64'h0;
    localparam csr_data_t MTVAL_RESET_VALUE = 64'h0;

    //CSR address bits [9:8] encode minimum privilege
    localparam logic [1:0] CSR_PRIV_U = 2'b00;
    localparam logic [1:0] CSR_PRIV_S = 2'b01;
    localparam logic [1:0] CSR_PRIV_R = 2'b10;
    localparam logic [1:0] CSR_PRIV_M = 2'b11;

    //CSR address bits [11:10] = 2'b11 indicates read-only
    localparam logic [1:0] CSR_ACCESS_READ_WRITE = 2'b00;
    localparam logic [1:0] CSR_ACCESS_READ_ONLY  = 2'b11;
endpackage:csr_pkg
