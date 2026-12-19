// 4-entry return-address stack, kept twice:
// speculative: pushed/popped when a predicted call/return is fetched
// committed: pushed/popped when the call/return resolves in EX (always correct path)
// On every redirect the speculative copy is restored from the committed copy
// *including* the operation the redirecting instruction itself performs.
module fetch_ras #(
    parameter int DEPTH = 4
)(
    input logic clk,
    input logic rst,
    input logic spec_push,
    input logic [63:0] spec_push_addr,
    input logic spec_pop,
    output logic spec_valid, // is speculative RAS non empty
    output logic [63:0] spec_top,
    //Committed inputs from the EX stage
    input logic com_push,
    input logic [63:0] com_push_addr,
    input logic com_pop,
    input logic recover // restore the speculative history from the committed history if the misprediction is encountered
);
    localparam int PW = $clog2(DEPTH);

    logic [63:0] s_data [DEPTH], c_data [DEPTH]; // Speculative RAS data, Committed RAS data
    logic [PW-1:0] s_ptr, c_ptr; //their pointers
    logic [PW:0] s_cnt, c_cnt; // and their respective counts

    // committed next state
    logic [63:0] cn_data [DEPTH];
    logic [PW-1:0] cn_ptr;
    logic [PW:0] cn_cnt;

    always_comb begin

        for (int i = 0; i < DEPTH; i++)  begin
            cn_data[i] = c_data[i];
        end

        cn_ptr = c_ptr;
        cn_cnt = c_cnt;
        if (com_push) begin
            cn_ptr = c_ptr + 1'b1;
            cn_data[c_ptr + 1'b1] = com_push_addr;
            cn_cnt = (c_cnt == DEPTH) ? c_cnt : c_cnt + 1'b1;
        end
        else if (com_pop && c_cnt != 0) begin
            cn_ptr = c_ptr - 1'b1;
            cn_cnt = c_cnt - 1'b1;
        end
    end

    assign spec_valid = recover ? (cn_cnt != 0) : (s_cnt != 0);
    assign spec_top = recover ? cn_data[cn_ptr] : s_data[s_ptr];

    always_ff @(posedge clk) begin
        if (rst) begin
            s_ptr <= '0;
            c_ptr <= '0;
            s_cnt <= '0;
            c_cnt <= '0;
        end else begin
            c_ptr <= cn_ptr;
            c_cnt <= cn_cnt;

            for (int i = 0; i < DEPTH; i++) begin
                c_data[i] <= cn_data[i];
            end
            if (recover) begin
                // restore from the committed copy, then apply this cycle's own call/return
                if (spec_push) begin
                    s_ptr <= cn_ptr + 1'b1;

                    for (int i = 0; i < DEPTH; i++) begin
                        s_data[i] <= cn_data[i];
                    end

                    s_data[cn_ptr + 1'b1] <= spec_push_addr;
                    s_cnt <= (cn_cnt == DEPTH) ? cn_cnt : cn_cnt + 1'b1;

                end
                else if (spec_pop && cn_cnt != 0) begin
                    s_ptr <= cn_ptr - 1'b1;
                    s_cnt <= cn_cnt - 1'b1;
                    for (int i = 0; i < DEPTH; i++)begin
                        s_data[i] <= cn_data[i];
                    end
                end
                else begin
                    s_ptr <= cn_ptr;
                    s_cnt <= cn_cnt;
                    for (int i = 0; i < DEPTH; i++)begin
                        s_data[i] <= cn_data[i];
                    end
                end
            end
            else if (spec_push) begin
                s_ptr <= s_ptr + 1'b1;
                s_data[s_ptr + 1'b1] <= spec_push_addr;
                s_cnt <= (s_cnt == DEPTH) ? s_cnt : s_cnt + 1'b1;
            end
            else if (spec_pop && s_cnt != 0) begin
                s_ptr <= s_ptr - 1'b1;
                s_cnt <= s_cnt - 1'b1;
            end
        end
    end
endmodule
