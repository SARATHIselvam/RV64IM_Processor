//This module is later included to the architecture in order to reduce the load use stall cycles

// Post-retire store buffer, DEPTH entries, drained in order.
//   * a store is allocated as it leaves MEM; it drains to D-MEM later
//   * two load queries (MEM stage and EX stage fast path) are answered against
//     every entry; the YOUNGEST overlapping entry decides:
//        covers all needed bytes -> forward its data
//        covers only some bytes  -> the load waits until the entries drain
module store_buffer #(
    parameter int XLEN  = 64,
    parameter int DEPTH = 4
)(
    input  logic            clk,
    input  logic            rst,
    input  logic            alloc,
    input  logic [XLEN-1:0] alloc_addr,
    input  logic [XLEN-1:0] alloc_data,        // already lane-aligned
    input  logic [7:0]      alloc_strb,
    output logic            full,
    output logic            empty,
    // drain side
    output logic            drain_valid,
    output logic [XLEN-1:0] drain_addr,
    output logic [XLEN-1:0] drain_data,
    output logic [7:0]      drain_strb,
    input  logic            drain_fire,
    input  logic            drain_rsp,         // response for the oldest issued entry
    // load queries
    input  logic            q0_en,
    input  logic [XLEN-1:0] q0_addr,
    input  logic [7:0]      q0_strb,
    output logic            q0_overlap,
    output logic            q0_full_cover,
    output logic [XLEN-1:0] q0_data,
    input  logic            q1_en,
    input  logic [XLEN-1:0] q1_addr,
    input  logic [7:0]      q1_strb,
    output logic            q1_overlap
);
    localparam int PW = $clog2(DEPTH);
    logic [XLEN-1:0] addr_q [DEPTH], data_q [DEPTH];
    logic [7:0]      strb_q [DEPTH];
    logic [PW-1:0]   head_q, tail_q;
    logic [PW:0]     cnt_q, iss_q;

    assign full  = (cnt_q == DEPTH);
    assign empty = (cnt_q == 0);
    assign drain_valid = (cnt_q > iss_q);
    assign drain_addr  = addr_q[head_q + PW'(iss_q)];
    assign drain_data  = data_q[head_q + PW'(iss_q)];
    assign drain_strb  = strb_q[head_q + PW'(iss_q)];

    always_comb begin : q0
        q0_overlap = 1'b0; q0_full_cover = 1'b0; q0_data = '0;
        for (int k = 0; k < DEPTH; k++) begin
            logic [PW-1:0] i; logic ov;
            i  = head_q + PW'(k);
            ov = q0_en && (k < cnt_q) && (addr_q[i][XLEN-1:3] == q0_addr[XLEN-1:3]) && |(strb_q[i] & q0_strb);
            if (ov) begin   // later k = younger entry, so the last overlap wins
                q0_overlap    = 1'b1;
                q0_full_cover = ((q0_strb & ~strb_q[i]) == 8'd0);
                q0_data       = data_q[i];
            end
        end
    end
    always_comb begin : q1
        q1_overlap = 1'b0;
        for (int k = 0; k < DEPTH; k++) begin
            logic [PW-1:0] i;
            i = head_q + PW'(k);
            if (q1_en && (k < cnt_q) && (addr_q[i][XLEN-1:3] == q1_addr[XLEN-1:3]) && |(strb_q[i] & q1_strb))
                q1_overlap = 1'b1;
        end
    end

    always_ff @(posedge clk) begin
        if (rst) begin
            head_q <= '0; tail_q <= '0; cnt_q <= '0; iss_q <= '0;
        end else begin
            if (alloc) begin
                addr_q[tail_q] <= alloc_addr; data_q[tail_q] <= alloc_data; strb_q[tail_q] <= alloc_strb;
                tail_q <= tail_q + 1'b1;
            end
            if (drain_rsp) head_q <= head_q + 1'b1;
            cnt_q <= cnt_q + (alloc ? 1'b1 : 1'b0) - (drain_rsp ? 1'b1 : 1'b0);
            iss_q <= iss_q + (drain_fire ? 1'b1 : 1'b0) - (drain_rsp ? 1'b1 : 1'b0);
        end
    end
endmodule
