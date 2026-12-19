// Physical-memory-attribute check done in MEM, before anything can retire:
// an access outside D-MEM raises an access fault (cause 5 load / 7 store)
// and sends no request. This keeps traps precise even though stores drain
// after retirement.
module lsu_pma_check #(
    parameter int XLEN = 64,
    parameter logic [XLEN-1:0] BASE  = 64'h0000_0000_0000_8000,
    parameter int BYTES = 32768
)(
    input logic check_en,
    input logic is_store,
    input logic [XLEN-1:0] addr,
    output pipe_pkg::exception_t pma_exc
);
    logic in_range;
    assign in_range = (addr >= BASE) && (addr < BASE + XLEN'(BYTES));
    always_comb begin
        pma_exc = '0;
        if (check_en && !in_range) begin
            pma_exc.valid = 1'b1;
            pma_exc.cause = is_store ? XLEN'(7) : XLEN'(5);
            pma_exc.tval  = addr;
        end
    end
endmodule
