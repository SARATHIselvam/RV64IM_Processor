module irq_ctrl(

    //CSR state inputs
    input logic [63:0] mstatus_value,
    input logic [63:0] mie_value,
    input logic [63:0] mip_value,

    //Pipeline / Precise interrupt control

    //assert when the processor reaches a safe instruction boundary
    input logic interrupt_boundary,

    //assert when a synchronous exception takes priority at the current architectura boundary
    input logic sync_exception_wins,

    //PC of the next instruction to execute after innterrupt return
    input logic [63:0] boundary_pc,

    //Trap countroller is ready to accept an interrupt
    input logic irq_ready,

    output logic irq_valid,
    output logic irq_accept,
    output csr_pkg::cause_t irq_cause,
    output logic [63:0] irq_pc,

    //Individual eligible interrupt indicators
    output logic mei_pending,
    output logic msi_pending,
    output logic mti_pending
    );

    import csr_pkg::*;

    logic global_irq_enable;

    assign global_irq_enable = mstatus_value[MSTATUS_MIE_BIT];

    always_comb begin
        mei_pending = mip_value[IRQ_MEIE_BIT] & mie_value[IRQ_MEIE_BIT];

        msi_pending = mip_value[IRQ_MSIE_BIT] & mie_value[IRQ_MSIE_BIT];

        mti_pending = mip_value[IRQ_MTIE_BIT] & mie_value[IRQ_MTIE_BIT];
    end

    //Interrupt priority selection
    //Priority: MEI > MSI > MTI
    always_comb begin
        irq_valid = 1'b0;
        irq_cause = 64'b0;
        irq_pc = boundary_pc;

        if (interrupt_boundary && global_irq_enable && !sync_exception_wins) begin
            if(mei_pending) begin
                irq_valid = 1'b1;

                irq_cause = MCAUSE_INTERRUPT_MASK | CAUSE_M_EXTERNAL_INTERRUPT;
            end
            else if (msi_pending) begin
                irq_valid = 1'b1;
                irq_cause = MCAUSE_INTERRUPT_MASK | CAUSE_M_SOFTWARE_INTERRUPT;
            end
            else if (mti_pending) begin
                irq_valid = 1'b1;
                irq_cause = MCAUSE_INTERRUPT_MASK | CAUSE_M_TIMER_INTERRUPT;
            end
        end
    end

    assign irq_accept = irq_valid && irq_ready;
endmodule
