module trap_ctrl(
    //trap accepted control
    input logic trap_allow,
    //selected synchronous exception from exc_arbiter
    input logic exc_valid,
    input logic [63:0] exc_pc,
    input csr_pkg::cause_t exc_cause,
    input logic [63:0] exc_tval,
    output logic exc_ready,
    //Interrupt request from irq_ctrl
    input logic irq_valid,
    input logic [63:0] irq_pc,
    input csr_pkg::cause_t irq_cause,
    output logic irq_ready,
    input logic [63:0] mtvec_value,
    //trap event information sent to CSR reg file
    output logic trap_update,
    output logic [63:0]trap_pc,
    output csr_pkg::cause_t trap_cause,
    output logic [63:0] trap_tval,
    //trap redirect information sent to pipeline control
    output logic trap_valid,
    output logic trap_accept,
    output logic [63:0] trap_target,
    output logic trap_redirect
    );
    import csr_pkg::*;
    logic [63:0] mtvec_base;
    logic [1:0] mtvec_mode;
    logic selected_is_interrupt;
    //decode mtvec
    assign mtvec_base = {mtvec_value[63:2],2'b00};
    assign mtvec_mode = mtvec_value[1:0];
    //Select trap source
    //synchronous exception has the high priority
    always_comb begin
        trap_valid = 1'b0;
        selected_is_interrupt = 1'b0;
        trap_pc = 64'd0;
        trap_cause = '0;
        trap_tval = 64'd0;
        if(exc_valid) begin
            trap_valid = 1'b1;
            trap_pc = exc_pc;
            trap_cause = exc_cause;
            trap_tval = exc_tval;
        end
        else if (irq_valid) begin
            trap_valid = 1'b1;
            selected_is_interrupt = 1'b1;
            trap_pc = irq_pc;
            trap_cause = irq_cause;
            trap_tval = 64'b0;
        end
    end
    //trap acceptance handshake
    assign exc_ready = trap_allow;
    //An interrupt is accepted only when no synchronous exception is fighting for the same boundary
    assign irq_ready = trap_allow && !exc_valid;
    assign trap_accept = trap_valid && trap_allow;
    assign trap_update = trap_accept;
    //calculating trap handler address
    always_comb begin
        trap_target = mtvec_base;
        if(selected_is_interrupt && (mtvec_mode == MTVEC_MODE_VECTORED)) begin
            trap_target = mtvec_base + ({1'b0, trap_cause[62:0]}<<2);
        end
    end
    //redirect pipeline
    assign trap_redirect = trap_accept;
endmodule
