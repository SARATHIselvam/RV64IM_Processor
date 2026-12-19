module csr_trap_top #(
    parameter logic [63:0] MVENDORID_VALUE = 64'd0,
    parameter logic [63:0] MARCHID_VALUE   = 64'd0,
    parameter logic [63:0] MIMPID_VALUE    = 64'd0,
    parameter logic [63:0] MHARTID_VALUE   = 64'd0
)(
    input logic clk,
    input logic rst,
    // =================================================
    // EX-STAGE CSR ACCESS LEGALITY
    // =================================================
    input logic csr_access_valid,
    input logic csr_access_read,
    input logic csr_access_write,
    input csr_pkg::csr_addr_t csr_access_addr,
    output logic csr_illegal,
    output logic csr_read_illegal,
    output logic csr_write_illegal,
    // =================================================
    // EX-STAGE CSR READ
    // =================================================
    input logic csr_read_enable,
    input csr_pkg::csr_addr_t csr_read_addr,
    output logic [63:0] csr_read_data,
    // =================================================
    // WB-STAGE CSR COMMIT
    // =================================================
    input logic csr_commit_enable,
    input csr_pkg::csr_addr_t csr_commit_addr,
    input logic [63:0] csr_commit_data,
    // =================================================
    // PRIVILEGE
    // =================================================
    input logic [1:0] current_privilege,
    // =================================================
    // INSTRUCTION RETIREMENT
    // =================================================
    input logic retire_valid,
    // =================================================
    // SYNCHRONOUS EXCEPTION CANDIDATES
    // =================================================
    // MEM - oldest
    input logic mem_exc_valid,
    input logic [63:0] mem_exc_pc,
    input csr_pkg::cause_t mem_exc_cause,
    input logic [63:0] mem_exc_tval,
    // EX
    input logic ex_exc_valid,
    input logic [63:0] ex_exc_pc,
    input csr_pkg::cause_t ex_exc_cause,
    input logic [63:0] ex_exc_tval,
    // ID
    input logic id_exc_valid,
    input logic [63:0] id_exc_pc,
    input csr_pkg::cause_t id_exc_cause,
    input logic [63:0] id_exc_tval,
    // IF - youngest
    input logic if_exc_valid,
    input logic [63:0] if_exc_pc,
    input csr_pkg::cause_t if_exc_cause,
    input logic [63:0] if_exc_tval,
    // =================================================
    // SELECTED EXCEPTION
    // =================================================
    output logic selected_exc_valid,
    output logic [63:0] selected_exc_pc,
    output csr_pkg::cause_t selected_exc_cause,
    output logic [63:0] selected_exc_tval,
    output logic mem_exc_selected,
    output logic ex_exc_selected,
    output logic id_exc_selected,
    output logic if_exc_selected,
    // Exception handshake
    output logic exc_ready,
    output logic exc_accept,
    // =================================================
    // INTERRUPT INPUTS
    // =================================================
    input logic software_irq_pending,
    input logic timer_irq_pending,
    input logic external_irq_pending,
    input logic interrupt_boundary,
    input logic sync_exception_wins,
    input logic [63:0] boundary_pc,
    // Interrupt handshake
    output logic irq_valid,
    output logic irq_accept,
    output csr_pkg::cause_t irq_cause,
    output logic [63:0] irq_pc,
    // Eligible interrupts
    output logic mei_pending,
    output logic msi_pending,
    output logic mti_pending,
    // =================================================
    // TRAP PIPELINE CONTROL
    // =================================================
    input logic trap_allow,
    output logic irq_ready,
    output logic trap_valid,
    output logic trap_accept,
    output logic trap_update,
    output logic [63:0] trap_pc,
    output csr_pkg::cause_t trap_cause,
    output logic [63:0] trap_tval,
    output logic [63:0] trap_target,
    output logic trap_redirect,
    // =================================================
    // MRET PIPELINE CONTROL
    // =================================================
    input logic mret_valid,
    input logic mret_allow,
    output logic mret_update,
    output logic mret_redirect,
    output logic [63:0] mret_target,
    // =================================================
    // CSR STATE VISIBILITY
    // =================================================
    output logic [63:0] mstatus_value,
    output logic [63:0] mie_value,
    output logic [63:0] mip_value,
    output logic [63:0] mtvec_value,
    output logic [63:0] mepc_value
);
    import csr_pkg::*;
    // =================================================
    // INTERNAL COUNTER INTERFACE
    // =================================================
    logic counter_read_enable;
    csr_addr_t counter_read_addr;
    logic [63:0] counter_read_data;
    logic counter_write_enable;
    csr_addr_t counter_write_addr;
    logic [63:0] counter_write_data;
    // =================================================
    // INTERNAL MRET CONTROL
    // =================================================
    logic mret_allow_internal;
    // =================================================
    // 1. CSR REGISTER FILE
    // =================================================
    csr_regfile #(
        .MVENDORID_VALUE (MVENDORID_VALUE),
        .MARCHID_VALUE   (MARCHID_VALUE),
        .MIMPID_VALUE    (MIMPID_VALUE),
        .MHARTID_VALUE   (MHARTID_VALUE)
    ) u_csr_regfile (
        .clk                  (clk),
        .rst                  (rst),
        // EX-stage access legality
        .csr_access_valid    (csr_access_valid),
        .csr_access_read     (csr_access_read),
        .csr_access_write    (csr_access_write),
        .csr_access_addr     (csr_access_addr),
        .csr_illegal         (csr_illegal),
        .csr_read_illegal    (csr_read_illegal),
        .csr_write_illegal   (csr_write_illegal),
        // EX-stage read
        .csr_read_enable     (csr_read_enable),
        .csr_read_addr       (csr_read_addr),
        .csr_read_data       (csr_read_data),
        // WB-stage commit
        .csr_commit_enable   (csr_commit_enable),
        .csr_commit_addr     (csr_commit_addr),
        .csr_commit_data     (csr_commit_data),
        // Privilege
        .current_privilege   (current_privilege),
        // Counter read
        .counter_read_enable (counter_read_enable),
        .counter_read_addr   (counter_read_addr),
        .counter_read_data   (counter_read_data),
        // Counter write
        .counter_write_enable(counter_write_enable),
        .counter_write_addr  (counter_write_addr),
        .counter_write_data  (counter_write_data),
        // Trap update
        .trap_update         (trap_update),
        .trap_pc             (trap_pc),
        .trap_cause          (trap_cause),
        .trap_tval           (trap_tval),
        // MRET update
        .mret_update         (mret_update),
        // Interrupt pending
        .software_irq_pending(software_irq_pending),
        .timer_irq_pending   (timer_irq_pending),
        .external_irq_pending(external_irq_pending),
        // Architectural state
        .mstatus_value       (mstatus_value),
        .mie_value           (mie_value),
        .mip_value           (mip_value),
        .mtvec_value         (mtvec_value),
        .mepc_value          (mepc_value)
    );
    // =================================================
    // 2. CSR COUNTERS
    // =================================================
    csr_counters u_csr_counters (
        .clk                 (clk),
        .rst                 (rst),
        // Counter read
        .counter_read_enable (counter_read_enable),
        .counter_read_addr   (counter_read_addr),
        .counter_read_data   (counter_read_data),
        // Counter write
        .counter_write_enable(counter_write_enable),
        .counter_write_addr  (counter_write_addr),
        .counter_write_data  (counter_write_data),
        // Retirement
        .retire_valid        (retire_valid)
    );
    // =================================================
    // 3. SYNCHRONOUS EXCEPTION ARBITER
    // =================================================
    exc_arbiter u_exc_arbiter (
        .mem_exc_valid      (mem_exc_valid),
        .mem_exc_pc         (mem_exc_pc),
        .mem_exc_cause      (mem_exc_cause),
        .mem_exc_tval       (mem_exc_tval),
        .ex_exc_valid       (ex_exc_valid),
        .ex_exc_pc          (ex_exc_pc),
        .ex_exc_cause       (ex_exc_cause),
        .ex_exc_tval        (ex_exc_tval),
        .id_exc_valid       (id_exc_valid),
        .id_exc_pc          (id_exc_pc),
        .id_exc_cause       (id_exc_cause),
        .id_exc_tval        (id_exc_tval),
        .if_exc_valid       (if_exc_valid),
        .if_exc_pc          (if_exc_pc),
        .if_exc_cause       (if_exc_cause),
        .if_exc_tval        (if_exc_tval),
        .selected_exc_valid (selected_exc_valid),
        .selected_exc_pc    (selected_exc_pc),
        .selected_exc_cause (selected_exc_cause),
        .selected_exc_tval  (selected_exc_tval),
        .mem_exc_selected   (mem_exc_selected),
        .ex_exc_selected    (ex_exc_selected),
        .id_exc_selected    (id_exc_selected),
        .if_exc_selected    (if_exc_selected)
    );
    // =================================================
    // 4. INTERRUPT CONTROLLER
    // =================================================
    irq_ctrl u_irq_ctrl (
        .mstatus_value      (mstatus_value),
        .mie_value          (mie_value),
        .mip_value          (mip_value),
        .interrupt_boundary (interrupt_boundary),
        .sync_exception_wins(sync_exception_wins),
        .boundary_pc        (boundary_pc),
        .irq_ready          (irq_ready),
        .irq_valid          (irq_valid),
        .irq_accept         (irq_accept),
        .irq_cause          (irq_cause),
        .irq_pc             (irq_pc),
        .mei_pending        (mei_pending),
        .msi_pending        (msi_pending),
        .mti_pending        (mti_pending)
    );
    // =================================================
    // 5. TRAP CONTROLLER
    // =================================================
    trap_ctrl u_trap_ctrl (
        .trap_allow    (trap_allow),
        // Synchronous exception
        .exc_valid     (selected_exc_valid),
        .exc_pc        (selected_exc_pc),
        .exc_cause     (selected_exc_cause),
        .exc_tval      (selected_exc_tval),
        .exc_ready     (exc_ready),
        // Interrupt
        .irq_valid     (irq_valid),
        .irq_pc        (irq_pc),
        .irq_cause     (irq_cause),
        .irq_ready     (irq_ready),
        // MTVEC
        .mtvec_value   (mtvec_value),
        // CSR update
        .trap_update   (trap_update),
        .trap_pc       (trap_pc),
        .trap_cause    (trap_cause),
        .trap_tval     (trap_tval),
        // Trap event
        .trap_valid    (trap_valid),
        .trap_accept   (trap_accept),
        // Redirect
        .trap_target   (trap_target),
        .trap_redirect (trap_redirect)
    );
    // =================================================
    // 6. EXCEPTION ACCEPTANCE
    // =================================================
    assign exc_accept = selected_exc_valid && exc_ready;
    // =================================================
    // 7. MRET CONTROLLER
    // =================================================
    // An accepted trap takes priority over MRET.
    assign mret_allow_internal =
        mret_allow && !trap_accept;
    mret_ctrl u_mret_ctrl (
        .mret_valid    (mret_valid),
        .mret_allow    (mret_allow_internal),
        .mepc_value    (mepc_value),
        .mret_update   (mret_update),
        .mret_redirect (mret_redirect),
        .mret_target   (mret_target)
    );
endmodule
