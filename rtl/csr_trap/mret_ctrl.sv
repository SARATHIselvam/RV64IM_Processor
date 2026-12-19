module mret_ctrl(
    //MRET instruction control
    input logic mret_valid,
    input logic mret_allow,
    //Current CSR values
    input logic [63:0] mepc_value,
    //CSR update interface
    output logic mret_update,
    //pipeline redirect interface
    output logic mret_redirect,
    output logic [63:0] mret_target
    );
    // MRET acceptance
    assign mret_update = mret_valid && mret_allow;
    //MRET address generation
    assign mret_target = mepc_value;
    //Pipelne redirect
    assign mret_redirect = mret_update;
endmodule
