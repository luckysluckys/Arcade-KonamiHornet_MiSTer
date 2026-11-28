// SPDX-License-Identifier: GPL-3.0-or-later
//
// The PPC's instruction fetches through a 1 KB two-way cache of 8-word lines, on port A (the
// PPC403GA has a 2 KB instruction cache; MAME does not model it, so neither its size nor its
// timing is the chip's). In game the PPC falls a frame behind at port A latency 10 without it
// (sim/board_tb +alat); on frame 7500's fetches this geometry misses 0.21% of instructions.
//
// The PPC has one fetch out at a time. A hit answers the clock after the request; a miss fills the
// line a word at a time through port A (the word, from the line's start, then the rest), then
// answers. The game runs from work RAM: a PPC store into a cached line drops the line, and a fill
// under way of that line is not kept. A request that arrives during pause waits in r_*.

module hornet_icache (
    input  logic        clk,
    input  logic        reset,
    input  logic        run,            // the PPC's clock enable: a request counts only then
    input  logic        pause,          // no lookup or fill starts

    // the PPC: port A word address (hornet_board ppc_port_a)
    input  logic        req,
    input  logic [22:0] addr,
    output logic        ack,
    output logic [31:0] rdata,

    // port A: a word request a pulse, answered by m_ack with m_rdata
    output logic        m_req,
    output logic [22:0] m_addr,
    input  logic        m_ack,
    input  logic [31:0] m_rdata,

    // PPC stores on port A, to drop the lines they fall in
    input  logic        st,
    input  logic [22:0] st_addr
);

// address: tag [22:9], set [8:3], word [2:0] (8 KB, 64 sets x 4 ways x 8 words; 2 M10K + 2 MLAB ways)
logic [13:0] tg0_lk, tg1_lk, tg2_lk, tg3_lk;
logic [13:0] tg0_st, tg1_st, tg2_st, tg3_st;
logic [63:0] v0, v1, v2, v3;
logic [63:0] plru0, plru1, plru2;       // 3-bit tree-PLRU per set
logic [31:0] q0, q1, q2, q3;

// a request: from the PPC this clock, or held from a pause
logic        r_v;
logic [22:0] r_a;
wire         in_v = r_v || (req && run);
wire  [22:0] in_a = r_v ? r_a : addr;

typedef enum logic [1:0] { C_IDLE, C_LOOK, C_FILL, C_DONE } c_t;
c_t          cs;
logic [22:0] l_a;                       // the request being answered
logic        l_h0, l_h1, l_h2, l_h3;
logic [2:0]  f_k;                       // the fill's next word, from the line's start
logic [1:0]  f_way;
logic        f_stale, f_wait;
logic [31:0] f_word;                    // the requested word, as it arrives

wire  [5:0]  in_set = in_a[8:3];
wire         l_hit  = l_h0 || l_h1 || l_h2 || l_h3;
assign ack = (cs == C_LOOK && l_hit) || cs == C_DONE;
// the PPC's next request comes in the clock of the last one's answer, so it is taken then too
wire         take = in_v && !pause && (cs == C_IDLE || ack);
wire  [8:0]  rd_a = {in_set, in_a[2:0]};
wire  [5:0]  l_set = l_a[8:3];
// stores, registered (the store's address decode is long): a fetch from the line in the store's
// clock or the next may still hit the old words (HACKS.md)
logic        stq;
logic [22:0] stq_a;
always_ff @(posedge clk) begin stq <= st && !reset; stq_a <= st_addr; end

wire tg0_we = (cs == C_FILL) && m_ack && (f_k == 3'd7) && (f_way == 2'd0);
wire tg1_we = (cs == C_FILL) && m_ack && (f_k == 3'd7) && (f_way == 2'd1);
wire tg2_we = (cs == C_FILL) && m_ack && (f_k == 3'd7) && (f_way == 2'd2);
wire tg3_we = (cs == C_FILL) && m_ack && (f_k == 3'd7) && (f_way == 2'd3);
sharc2_lutram #(.AW(6), .DW(14)) u_tg0_lk (.clk, .we(tg0_we), .wa(l_set), .wd(l_a[22:9]), .ra(in_set),     .rd(tg0_lk));
sharc2_lutram #(.AW(6), .DW(14)) u_tg1_lk (.clk, .we(tg1_we), .wa(l_set), .wd(l_a[22:9]), .ra(in_set),     .rd(tg1_lk));
sharc2_lutram #(.AW(6), .DW(14)) u_tg2_lk (.clk, .we(tg2_we), .wa(l_set), .wd(l_a[22:9]), .ra(in_set),     .rd(tg2_lk));
sharc2_lutram #(.AW(6), .DW(14)) u_tg3_lk (.clk, .we(tg3_we), .wa(l_set), .wd(l_a[22:9]), .ra(in_set),     .rd(tg3_lk));
sharc2_lutram #(.AW(6), .DW(14)) u_tg0_st (.clk, .we(tg0_we), .wa(l_set), .wd(l_a[22:9]), .ra(stq_a[8:3]), .rd(tg0_st));
sharc2_lutram #(.AW(6), .DW(14)) u_tg1_st (.clk, .we(tg1_we), .wa(l_set), .wd(l_a[22:9]), .ra(stq_a[8:3]), .rd(tg1_st));
sharc2_lutram #(.AW(6), .DW(14)) u_tg2_st (.clk, .we(tg2_we), .wa(l_set), .wd(l_a[22:9]), .ra(stq_a[8:3]), .rd(tg2_st));
sharc2_lutram #(.AW(6), .DW(14)) u_tg3_st (.clk, .we(tg3_we), .wa(l_set), .wd(l_a[22:9]), .ra(stq_a[8:3]), .rd(tg3_st));

wire         st_hit0 = stq && v0[stq_a[8:3]] && tg0_st == stq_a[22:9];
wire         st_hit1 = stq && v1[stq_a[8:3]] && tg1_st == stq_a[22:9];
wire         st_hit2 = stq && v2[stq_a[8:3]] && tg2_st == stq_a[22:9];
wire         st_hit3 = stq && v3[stq_a[8:3]] && tg3_st == stq_a[22:9];

// Ways 0..1 in M10K (4 M10K), ways 2..3 in MLAB (0 extra M10K)
logic        f_we;
logic [8:0]  f_wa;
always_comb begin
    f_we = cs == C_FILL && m_ack;
    f_wa = {l_set, f_k};
end
hornet_sdpram #(.AW(9), .DW(32), .RAM_TYPE("M10K"), .WORD(1)) u_w0 (.clk,
    .a_addr(f_wa), .a_be({4{f_we && f_way == 2'd0}}), .a_wdata(m_rdata),
    .b_addr(rd_a), .b_rdata(q0));
hornet_sdpram #(.AW(9), .DW(32), .RAM_TYPE("M10K"), .WORD(1)) u_w1 (.clk,
    .a_addr(f_wa), .a_be({4{f_we && f_way == 2'd1}}), .a_wdata(m_rdata),
    .b_addr(rd_a), .b_rdata(q1));
hornet_sdpram #(.AW(9), .DW(32), .RAM_TYPE("MLAB"), .WORD(1)) u_w2 (.clk,
    .a_addr(f_wa), .a_be({4{f_we && f_way == 2'd2}}), .a_wdata(m_rdata),
    .b_addr(rd_a), .b_rdata(q2));
hornet_sdpram #(.AW(9), .DW(32), .RAM_TYPE("MLAB"), .WORD(1)) u_w3 (.clk,
    .a_addr(f_wa), .a_be({4{f_we && f_way == 2'd3}}), .a_wdata(m_rdata),
    .b_addr(rd_a), .b_rdata(q3));

assign rdata = cs == C_DONE ? f_word : l_h3 ? q3 : l_h2 ? q2 : l_h1 ? q1 : q0;
wire   c_miss = (cs == C_LOOK) && !l_hit && !pause;
wire   f_more = (cs == C_FILL) && m_ack && (f_k != 3'd7);
assign m_req  = !reset && (c_miss || f_more);
assign m_addr = {l_a[22:3], c_miss ? 3'd0 : (f_k + 3'd1)};

wire [1:0] victim_way = !v0[l_set] ? 2'd0 : !v1[l_set] ? 2'd1 : !v2[l_set] ? 2'd2 : !v3[l_set] ? 2'd3
                      : plru0[l_set] ? {1'b1, plru2[l_set]} : {1'b0, plru1[l_set]};

always_ff @(posedge clk) begin
    if (req && run && !r_v && !take) begin r_v <= 1'b1; r_a <= addr; end
    if (take) begin
        r_v <= 1'b0;
        l_a <= in_a;
        l_h0 <= v0[in_set] && tg0_lk == in_a[22:9] && !(st_hit0 && stq_a[8:3] == in_set);
        l_h1 <= v1[in_set] && tg1_lk == in_a[22:9] && !(st_hit1 && stq_a[8:3] == in_set);
        l_h2 <= v2[in_set] && tg2_lk == in_a[22:9] && !(st_hit2 && stq_a[8:3] == in_set);
        l_h3 <= v3[in_set] && tg3_lk == in_a[22:9] && !(st_hit3 && stq_a[8:3] == in_set);
        cs <= C_LOOK;
    end else case (cs)
    C_LOOK:
        if (l_hit) begin
            if (l_h0)      begin plru0[l_set] <= 1'b1; plru1[l_set] <= 1'b1; end
            else if (l_h1) begin plru0[l_set] <= 1'b1; plru1[l_set] <= 1'b0; end
            else if (l_h2) begin plru0[l_set] <= 1'b0; plru2[l_set] <= 1'b1; end
            else           begin plru0[l_set] <= 1'b0; plru2[l_set] <= 1'b0; end
            cs <= C_IDLE;
        end else if (!pause) begin
            f_way <= victim_way; f_k <= 3'd0; f_stale <= 1'b0; f_wait <= 1'b1;
            case (victim_way)
                2'd0: v0[l_set] <= 1'b0;
                2'd1: v1[l_set] <= 1'b0;
                2'd2: v2[l_set] <= 1'b0;
                2'd3: v3[l_set] <= 1'b0;
            endcase
            cs <= C_FILL;
        end
    C_FILL: if (m_ack) begin
        if (f_k == l_a[2:0]) f_word <= m_rdata;
        f_k <= f_k + 3'd1;
        if (f_k == 3'd7) begin
            case (f_way)
                2'd0: begin v0[l_set] <= !f_stale; plru0[l_set] <= 1'b1; plru1[l_set] <= 1'b1; end
                2'd1: begin v1[l_set] <= !f_stale; plru0[l_set] <= 1'b1; plru1[l_set] <= 1'b0; end
                2'd2: begin v2[l_set] <= !f_stale; plru0[l_set] <= 1'b0; plru2[l_set] <= 1'b1; end
                2'd3: begin v3[l_set] <= !f_stale; plru0[l_set] <= 1'b0; plru2[l_set] <= 1'b0; end
            endcase
            cs <= C_DONE;
        end
    end
    C_DONE: cs <= C_IDLE;
    default: cs <= C_IDLE;
    endcase
    // stores: drop the lines; a fill of the line is not kept
    if (st_hit0) v0[stq_a[8:3]] <= 1'b0;
    if (st_hit1) v1[stq_a[8:3]] <= 1'b0;
    if (st_hit2) v2[stq_a[8:3]] <= 1'b0;
    if (st_hit3) v3[stq_a[8:3]] <= 1'b0;
    if (stq && (cs == C_FILL || cs == C_LOOK) && stq_a[22:3] == l_a[22:3]) f_stale <= 1'b1;
    if (reset) begin cs <= C_IDLE; v0 <= '0; v1 <= '0; v2 <= '0; v3 <= '0; plru0 <= '0; plru1 <= '0; plru2 <= '0; r_v <= 1'b0; end
end

endmodule
