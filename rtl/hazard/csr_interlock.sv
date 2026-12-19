module csr_interlock #(
    parameter logic [11:0] MSTATUS_ADDR = 12'h300
)(
    //Younger instruction in ID
    input logic decode_valid,
    input logic decode_csr_enable,
    input logic decode_csr_read_enable,
    input logic [11:0] decode_csr_addr,
    //Older instruction in ID/EX
    input logic id_ex_valid,
    input logic id_ex_csr_write_en,
    input logic [11:0] id_ex_csr_addr,
    input logic id_ex_exception,
    input logic id_ex_mret,
    //Older instruction in EX/MEM
    input logic ex_mem_valid,
    input logic ex_mem_csr_write_en,
    input logic [11:0] ex_mem_csr_addr,
    input logic ex_mem_exception,
    input logic ex_mem_mret,
    //Older instruction in MEM/WB
    input logic mem_wb_valid,
    input logic mem_wb_csr_write_en,
    input logic [11:0] mem_wb_csr_addr,
    input logic mem_wb_exception,
    input logic mem_wb_mret,
    output logic csr_interlock
    );
    logic decode_csr_read;
    //CSR RAW hazards
    logic id_ex_csr_match;
    logic ex_mem_csr_match;
    logic mem_wb_csr_match;
    //MRET-related MSTATUS hazards
    logic id_ex_mret_mstatus_hazard;
    logic ex_mem_mret_mstatus_hazard;
    logic mem_wb_mret_mstatus_hazard;
    always_comb begin
        decode_csr_read = 1'b0;
        id_ex_csr_match = 1'b0;
        ex_mem_csr_match = 1'b0;
        mem_wb_csr_match = 1'b0;
        id_ex_mret_mstatus_hazard = 1'b0;
        ex_mem_mret_mstatus_hazard = 1'b0;
        mem_wb_mret_mstatus_hazard = 1'b0;
        csr_interlock = 1'b0;
        //Does the younger instruction read the CSR
        decode_csr_read = decode_valid && decode_csr_enable && decode_csr_read_enable;
        //CSR address comparisons
        id_ex_csr_match = decode_csr_read && id_ex_valid && id_ex_csr_write_en && !id_ex_exception && (decode_csr_addr == id_ex_csr_addr);
        ex_mem_csr_match = decode_csr_read && ex_mem_valid && ex_mem_csr_write_en && !ex_mem_exception && (decode_csr_addr == ex_mem_csr_addr);
        mem_wb_csr_match = decode_csr_read && mem_wb_valid && mem_wb_csr_write_en && !mem_wb_exception && (decode_csr_addr == mem_wb_csr_addr);
        //MRET interlock
        id_ex_mret_mstatus_hazard = decode_csr_read && (decode_csr_addr == MSTATUS_ADDR) && id_ex_valid && id_ex_mret && !id_ex_exception;
        ex_mem_mret_mstatus_hazard = decode_csr_read && (decode_csr_addr == MSTATUS_ADDR) && ex_mem_valid && ex_mem_mret && !ex_mem_exception;
        mem_wb_mret_mstatus_hazard = decode_csr_read && (decode_csr_addr == MSTATUS_ADDR) && mem_wb_valid && mem_wb_mret && !mem_wb_exception;
        //Final interlock
        csr_interlock = id_ex_csr_match || ex_mem_csr_match || mem_wb_csr_match || id_ex_mret_mstatus_hazard || ex_mem_mret_mstatus_hazard || mem_wb_mret_mstatus_hazard;
    end
endmodule
