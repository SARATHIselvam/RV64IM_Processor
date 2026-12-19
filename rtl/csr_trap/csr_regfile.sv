module csr_regfile #(
    parameter logic [63:0] MVENDORID_VALUE = 64'd0,
    parameter logic [63:0] MARCHID_VALUE   = 64'd0,
    parameter logic [63:0] MIMPID_VALUE    = 64'd0,
    parameter logic [63:0] MHARTID_VALUE   = 64'd0
)(
    input logic clk,
    input logic rst,
    //EX-stage CSR access legality interface
    input logic csr_access_valid,
    input logic csr_access_read,
    input logic csr_access_write,
    input csr_pkg::csr_addr_t csr_access_addr,
    output logic csr_illegal,
    output logic csr_read_illegal,
    output logic csr_write_illegal,
    //EX-stage CSR read interface
    input logic csr_read_enable,
    input csr_pkg::csr_addr_t csr_read_addr,
    output logic [63:0] csr_read_data,
    //WB-stage CSR commit interface
    input logic csr_commit_enable,
    input csr_pkg::csr_addr_t csr_commit_addr,
    input logic [63:0] csr_commit_data,
    //Current privilege mode
    input logic [1:0] current_privilege,
    //Counter read interface
    output logic counter_read_enable,
    output csr_pkg::csr_addr_t counter_read_addr,
    input logic [63:0] counter_read_data,
    //Counter write interface
    output logic counter_write_enable,
    output csr_pkg::csr_addr_t counter_write_addr,
    output logic [63:0] counter_write_data,
    //Trap entry interface
    input logic trap_update,
    input logic [63:0] trap_pc,
    input csr_pkg::cause_t trap_cause,
    input logic [63:0] trap_tval,
    //MRET interface
    input logic mret_update,
    //Hardware interrupt pending inputs
    input logic software_irq_pending,
    input logic timer_irq_pending,
    input logic external_irq_pending,
    //CSR state outputs
    output logic [63:0] mstatus_value,
    output logic [63:0] mie_value,
    output logic [63:0] mip_value,
    output logic [63:0] mtvec_value,
    output logic [63:0] mepc_value
);
    import csr_pkg::*;
    //CSR STORAGE
    logic [63:0] mstatus_q;
    logic [63:0] mie_q;
    logic [63:0] mtvec_q;
    logic [63:0] mscratch_q;
    logic [63:0] mepc_q;
    logic [63:0] mcause_q;
    logic [63:0] mtval_q;
    logic msip_q;
    logic [63:0] mip_comb;
    //Next-state signals
    logic [63:0] mstatus_d;
    logic [63:0] mie_d;
    logic [63:0] mtvec_d;
    logic [63:0] mscratch_d;
    logic [63:0] mepc_d;
    logic [63:0] mcause_d;
    logic [63:0] mtval_d;
    logic msip_d;
    //CSR address classification
    function automatic logic csr_supported(
        input csr_addr_t addr
    );
        case (addr)
            CSR_MSTATUS,
            CSR_MISA,
            CSR_MIE,
            CSR_MTVEC,
            CSR_MSCRATCH,
            CSR_MEPC,
            CSR_MCAUSE,
            CSR_MTVAL,
            CSR_MIP,
            CSR_MVENDORID,
            CSR_MARCHID,
            CSR_MIMPID,
            CSR_MHARTID,
            CSR_MCYCLE,
            CSR_MINSTRET,
            CSR_CYCLE,
            CSR_INSTRET:
                csr_supported = 1'b1;
            default:
                csr_supported = 1'b0;
        endcase
    endfunction
    // CSR address bits [11:10] encode read/write access.
    // 2'b11 means read-only.
    function automatic logic csr_is_read_only(
        input csr_addr_t addr
    );
        if ((addr == CSR_MISA) || (addr[11:10] == CSR_ACCESS_READ_ONLY))
            csr_is_read_only = 1'b1;
        else
            csr_is_read_only = 1'b0;
    endfunction
    function automatic logic csr_is_counter(
        input csr_addr_t addr
    );
        case (addr)
            CSR_MCYCLE,
            CSR_MINSTRET,
            CSR_CYCLE,
            CSR_INSTRET:
                csr_is_counter = 1'b1;
            default:
                csr_is_counter = 1'b0;
        endcase
    endfunction
    //CSR ACCESS LEGALITY
    always_comb begin
        csr_read_illegal  = 1'b0;
        csr_write_illegal = 1'b0;
        if (csr_access_valid) begin
            //read access legality
            if (csr_access_read) begin
                if (!csr_supported(csr_access_addr))
                    csr_read_illegal = 1'b1;
                //CSR address bits [9:8] specify minimum privilege required.
                else if ( current_privilege < csr_access_addr[9:8])
                    csr_read_illegal = 1'b1;
            end
            //Write access legality
            if (csr_access_write) begin
                if (!csr_supported(csr_access_addr))
                    csr_write_illegal = 1'b1;
                else if (current_privilege < csr_access_addr[9:8])
                    csr_write_illegal = 1'b1;
                //Read-only CSR cannot be written.
                else if (csr_is_read_only(csr_access_addr))
                    csr_write_illegal = 1'b1;
            end
        end
        csr_illegal = csr_read_illegal | csr_write_illegal;
    end
    //INTERRUPT PENDING REGISTER VIEW
    always_comb begin
        mip_comb = 64'd0;
        //machine software interrupt pending
        mip_comb[IRQ_MSIE_BIT] = msip_q | software_irq_pending;
        //machine timer interrupt pending
        mip_comb[IRQ_MTIE_BIT] = timer_irq_pending;
        //machine external interrupt pending
        mip_comb[IRQ_MEIE_BIT] = external_irq_pending;
    end
    //CSR STATE OUTPUTS
    assign mstatus_value = mstatus_q;
    assign mie_value = mie_q;
    assign mip_value = mip_comb;
    assign mtvec_value = (csr_commit_enable && csr_commit_addr == CSR_MTVEC)   // FIX 4
        ? {csr_commit_data[63:2], (csr_commit_data[1:0] == MTVEC_MODE_VECTORED) ? MTVEC_MODE_VECTORED : MTVEC_MODE_DIRECT}
        : mtvec_q;
    assign mepc_value = mepc_q;
    //CSR READ MULTIPLEXER
    always_comb begin
        csr_read_data = 64'd0;
        counter_read_enable = 1'b0;
        counter_read_addr = csr_read_addr;
        if (csr_read_enable && csr_access_valid && csr_access_read && !csr_read_illegal) begin
            case (csr_read_addr)
                // Machine trap setup CSRs
                CSR_MSTATUS:
                    csr_read_data = mstatus_q;
                CSR_MISA:
                    csr_read_data = MISA_RESET_VALUE;
                CSR_MIE:
                    csr_read_data = mie_q;
                CSR_MTVEC:
                    csr_read_data = mtvec_q;
                // Machine trap handling CSRs
                CSR_MSCRATCH:
                    csr_read_data = mscratch_q;
                CSR_MEPC:
                    csr_read_data = mepc_q;
                CSR_MCAUSE:
                    csr_read_data = mcause_q;
                CSR_MTVAL:
                    csr_read_data = mtval_q;
                CSR_MIP:
                    csr_read_data = mip_comb;
                // Machine information CSRs
                CSR_MVENDORID:
                    csr_read_data = MVENDORID_VALUE;
                CSR_MARCHID:
                    csr_read_data = MARCHID_VALUE;
                CSR_MIMPID:
                    csr_read_data = MIMPID_VALUE;
                CSR_MHARTID:
                    csr_read_data = MHARTID_VALUE;
                // Counter CSRs
                CSR_MCYCLE,
                CSR_MINSTRET,
                CSR_CYCLE,
                CSR_INSTRET: begin
                    counter_read_enable = 1'b1;
                    counter_read_addr = csr_read_addr;
                    csr_read_data = counter_read_data;
                end
                default:
                    csr_read_data = 64'd0;
            endcase
        end
    end
    //below modules changed after bugs
    // =================================================
    // 7. COUNTER WRITE INTERFACE
    // =================================================
    // This is a WB commit interface.
    // Legality was checked earlier in EX.
    // Read-only aliases cannot reach this interface
    // as valid architectural writes.
    always_comb begin
        counter_write_enable = 1'b0;
        counter_write_addr   = csr_commit_addr;
        counter_write_data   = csr_commit_data;
        if (csr_commit_enable &&
            csr_is_counter(csr_commit_addr)) begin
            counter_write_enable = 1'b1;
        end
    end
    // =================================================
    // 8. CSR NEXT-STATE LOGIC
    // =================================================
    always_comb begin
        // ---------------------------------------------
        // Default: retain current state
        // ---------------------------------------------
        mstatus_d  = mstatus_q;
        mie_d      = mie_q;
        mtvec_d    = mtvec_q;
        mscratch_d = mscratch_q;
        mepc_d     = mepc_q;
        mcause_d   = mcause_q;
        mtval_d    = mtval_q;
        msip_d     = msip_q;
        // ---------------------------------------------
        // First: older WB CSR commit
        // ---------------------------------------------
        if (csr_commit_enable) begin
            case (csr_commit_addr)
                CSR_MSTATUS: begin
                    mstatus_d[MSTATUS_MIE_BIT] =
                        csr_commit_data[MSTATUS_MIE_BIT];
                    mstatus_d[MSTATUS_MPIE_BIT] =
                        csr_commit_data[MSTATUS_MPIE_BIT];
                    // Machine-mode-only implementation
                    mstatus_d[
                        MSTATUS_MPP_MSB:MSTATUS_MPP_LSB
                    ] = MSTATUS_MPP_M;
                end
                CSR_MIE: begin
                    mie_d = 64'b0;
                    mie_d[IRQ_MSIE_BIT] =
                        csr_commit_data[IRQ_MSIE_BIT];
                    mie_d[IRQ_MTIE_BIT] =
                        csr_commit_data[IRQ_MTIE_BIT];
                    mie_d[IRQ_MEIE_BIT] =
                        csr_commit_data[IRQ_MEIE_BIT];
                end
                CSR_MTVEC: begin
                    if (
                        csr_commit_data[
                            MTVEC_MODE_MSB:MTVEC_MODE_LSB
                        ] == MTVEC_MODE_VECTORED
                    ) begin
                        mtvec_d = {
                            csr_commit_data[63:2],
                            MTVEC_MODE_VECTORED
                        };
                    end
                    else begin
                        // Unsupported modes become direct mode
                        mtvec_d = {
                            csr_commit_data[63:2],
                            MTVEC_MODE_DIRECT
                        };
                    end
                end
                CSR_MSCRATCH:
                    mscratch_d = csr_commit_data;
                CSR_MEPC: begin
                    // IALIGN=32: mepc[1:0] must be zero
                    mepc_d = {
                        csr_commit_data[63:2],
                        2'b00
                    };
                end
                CSR_MCAUSE:
                    mcause_d = csr_commit_data;
                CSR_MTVAL:
                    mtval_d = csr_commit_data;
                CSR_MIP:
                    msip_d = csr_commit_data[IRQ_MSIE_BIT];
                default: begin
                    // Counter writes are handled by csr_counters.
                    // MISA and read-only CSRs are not writable.
                end
            endcase
        end
        // ---------------------------------------------
        // Second: architectural control event
        // ---------------------------------------------
        // Trap has priority over MRET.
        // Older WB CSR writes are applied first.
        // Trap/MRET updates therefore take priority
        // over writes to overlapping state in this cycle.
        if (trap_update) begin
            // Save exception/interrupt PC
            mepc_d = {
                trap_pc[63:2],
                2'b00
            };
            // Save cause
            mcause_d = trap_cause;
            // Save trap value
            mtval_d = trap_tval;
            // MPIE <- previous MIE
            mstatus_d[MSTATUS_MPIE_BIT] =
                mstatus_d[MSTATUS_MIE_BIT];
            // MIE <- 0
            mstatus_d[MSTATUS_MIE_BIT] =
                MSTATUS_INT_DISABLE;
            // MPP <- Machine mode
            mstatus_d[
                MSTATUS_MPP_MSB:MSTATUS_MPP_LSB
            ] = MSTATUS_MPP_M;
        end
        else if (mret_update) begin
            // MIE <- MPIE
            mstatus_d[MSTATUS_MIE_BIT] =
                mstatus_d[MSTATUS_MPIE_BIT];
            // MPIE <- 1
            mstatus_d[MSTATUS_MPIE_BIT] =
                MSTATUS_INT_ENABLE;
            // MPP <- Machine mode
            // This implementation supports M-mode only.
            mstatus_d[
                MSTATUS_MPP_MSB:MSTATUS_MPP_LSB
            ] = MSTATUS_MPP_M;
        end
    end
    // =================================================
    // 9. SEQUENTIAL CSR STORAGE
    // =================================================
    always_ff @(posedge clk) begin
        if (rst) begin
            mstatus_q  <= MSTATUS_RESET_VALUE;
            mie_q      <= MIE_RESET_VALUE;
            mtvec_q    <= 64'b0;
            mscratch_q <= MSCRATCH_RESET_VALUE;
            mepc_q     <= 64'b0;
            mcause_q   <= MCAUSE_RESET_VALUE;
            mtval_q    <= MTVAL_RESET_VALUE;
            msip_q     <= 1'b0;
        end
        else begin
            mstatus_q  <= mstatus_d;
            mie_q      <= mie_d;
            mtvec_q    <= mtvec_d;
            mscratch_q <= mscratch_d;
            mepc_q     <= mepc_d;
            mcause_q   <= mcause_d;
            mtval_q    <= mtval_d;
            msip_q     <= msip_d;
        end
    end
endmodule
