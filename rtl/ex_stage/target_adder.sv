module target_adder #(
    parameter int XLEN = 64
)(
    //current instruction pc
    input logic [XLEN-1:0] pc,
    //Forwarded RS1 value for JALR
    input logic [XLEN-1:0] rs1_data,
    //Sign-extended B-type or J-type or I-type Immediate
    input logic [XLEN-1:0] imm,
    //Select JALR target generation
    input logic is_jalr,
    //Calculated control transfer target
    output logic [XLEN-1:0] target
    );
    logic [XLEN -1:0] pc_relative_target;
    logic [XLEN -1:0] jalr_target;
    always_comb begin
        //Branch and JAL target: PC + immediate
        pc_relative_target = pc + imm;
        //JALR target: (RS1 + immediate) & ~1
        jalr_target = (rs1_data + imm) & {{(XLEN -1){1'b1}}, 1'b0};
        //Select target
        if(is_jalr)
            target = jalr_target;
        else
            target = pc_relative_target;
    end
endmodule
