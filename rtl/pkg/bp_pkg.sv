// Branch-prediction types shared by fetch (lookup) and EX (training).
package bp_pkg;
    typedef enum logic [1:0] {
        BP_COND = 2'd0,   // conditional branch: direction from the 2-bit counter
        BP_JUMP = 2'd1,   // JAL / non-call, non-return JALR: always taken
        BP_CALL = 2'd2,   // JAL/JALR with rd = x1/x5: always taken, pushes the RAS
        BP_RET  = 2'd3    // JALR x0, x1/x5: always taken, target from the RAS
    } bp_type_t;
endpackage
