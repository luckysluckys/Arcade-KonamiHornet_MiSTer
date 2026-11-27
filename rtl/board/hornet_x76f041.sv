// SPDX-License-Identifier: GPL-3.0-or-later
//
// X76F041 Secure SerialFlash security EEPROM for Konami Hornet.
// Modelled after MAME's src/devices/machine/x76f041.cpp (smf).
// Author / Contributor: ΠΑΥΛΙΔΗΣ ΑΠΟΣΤΟΛΟΣ
//
// Image layout (548 bytes, matching MAME's "security_eeprom" region):
//   0x000..0x003 (  4 B): response_to_reset
//   0x004..0x00B (  8 B): write_password
//   0x00C..0x013 (  8 B): read_password
//   0x014..0x01B (  8 B): configuration_password
//   0x01C..0x023 (  8 B): configuration_registers (BCR1, BCR2, CR, RR, RC, ...)
//   0x024..0x223 (512 B): data array (4 x 128 bytes)

module hornet_x76f041 (
    input  logic       clk,
    input  logic       reset,

    // Serial pins from sysreg_w[3] (cs) and sysreg_w[4] (rst, sda, scl)
    input  logic       cs_we,
    input  logic       cs_in,
    input  logic       io_we,
    input  logic       rst_in,
    input  logic       sda_in,
    input  logic       scl_in,
    output logic       sda_out,

    // Image load (548 bytes, while board is in reset / held)
    input  logic       ld_we,
    input  logic [9:0] ld_addr,
    input  logic [7:0] ld_data
);

localparam logic [7:0]
    CMD_WRITE      = 8'h00,
    CMD_READ       = 8'h20,
    CMD_WRITE_CFG  = 8'h40,
    CMD_READ_CFG   = 8'h60,
    CMD_CONFIG     = 8'h80;

localparam logic [7:0]
    CFG_PROG_WPW   = 8'h00,
    CFG_PROG_RPW   = 8'h10,
    CFG_PROG_CPW   = 8'h20,
    CFG_RST_WPW    = 8'h30,
    CFG_RST_RPW    = 8'h40,
    CFG_PROG_REGS  = 8'h50,
    CFG_READ_REGS  = 8'h60,
    CFG_MASS_PROG  = 8'h70,
    CFG_MASS_ERASE = 8'h80;

typedef enum logic [3:0] {
    ST_STOP,
    ST_RTR,
    ST_LOAD_CMD,
    ST_LOAD_ADDR,
    ST_LOAD_PW,
    ST_VERIFY_PW,
    ST_READ_DATA,
    ST_WRITE_DATA,
    ST_CFG_WRITE_DATA,
    ST_READ_CFG_REGS,
    ST_WRITE_CFG_REGS,
    ST_PROG_WPW,
    ST_PROG_RPW,
    ST_PROG_CPW,
    ST_RST_PW
} state_t;

// Persistent EEPROM contents (kept across board reset, loaded via ld_we)
logic [7:0] rtr [4];
logic [7:0] wpw [8];
logic [7:0] rpw [8];
logic [7:0] cpw [8];
logic [7:0] cfg [8];
(* ramstyle = "MLAB" *) logic [7:0] data_mem [512];

// Runtime serial protocol state
logic       m_cs, m_rst, m_scl, m_sdaw, m_sdar;
state_t     m_state;
logic [7:0] m_shift;
logic [3:0] m_bit;
logic [7:0] m_byte;
logic [7:0] m_cmd;
logic [7:0] m_addr;
logic       m_pw_ok;
logic [7:0] m_wbuf [8];
logic [7:0] m_pw_tmp [16];

// Single-port 8-byte sequential writeback for data_mem (avoids multi-port FF inference)
logic       wb_active;
logic [2:0] wb_idx;
logic [8:0] wb_base;

wire [8:0] blk_off  = {m_cmd[0], m_addr};
wire [8:0] data_off = {blk_off[8:7], 7'(blk_off[6:0] + m_byte[6:0])};

// Single-port RAM interface for data_mem (clean M10K/MLAB inference)
wire       dm_we   = ld_we ? (ld_addr >= 10'd36 && ld_addr < 10'd548) : wb_active;
wire [8:0] dm_addr = ld_we ? 9'(ld_addr - 10'd36) :
                     wb_active ? {wb_base[8:7], 7'(wb_base[6:0] + {4'b0, wb_idx})} : data_off;
wire [7:0] dm_wd   = ld_we ? ld_data : m_wbuf[wb_idx];
logic [7:0] dm_q;

always_ff @(posedge clk) begin
    if (dm_we) data_mem[dm_addr] <= dm_wd;
    dm_q <= data_mem[dm_addr];
end

assign sda_out = m_cs ? 1'b1 : m_sdar;

// Helper: pick active password byte at index idx
function automatic logic [7:0] pw_byte(input logic [7:0] cmd, input logic [7:0] addr, input logic [2:0] idx);
    case (cmd[7:5])
    3'b000: pw_byte = wpw[idx];
    3'b001: pw_byte = rpw[idx];
    3'b100: begin
        if (addr == CFG_PROG_WPW)      pw_byte = wpw[idx];
        else if (addr == CFG_PROG_RPW) pw_byte = rpw[idx];
        else                           pw_byte = cpw[idx];
    end
    default: pw_byte = cpw[idx];
    endcase
endfunction

// Helper: compute next state after password_ok()
function automatic state_t next_after_pw_ok(input logic [7:0] cmd, input logic [7:0] addr);
    case (cmd[7:5])
    3'b000: next_after_pw_ok = ST_WRITE_DATA;
    3'b001: next_after_pw_ok = ST_READ_DATA;
    3'b010: next_after_pw_ok = ST_CFG_WRITE_DATA;
    3'b011: next_after_pw_ok = ST_READ_DATA;
    3'b100: case (addr)
        CFG_PROG_WPW:  next_after_pw_ok = ST_PROG_WPW;
        CFG_PROG_RPW:  next_after_pw_ok = ST_PROG_RPW;
        CFG_PROG_CPW:  next_after_pw_ok = ST_PROG_CPW;
        CFG_RST_WPW:   next_after_pw_ok = ST_RST_PW;
        CFG_RST_RPW:   next_after_pw_ok = ST_RST_PW;
        CFG_PROG_REGS: next_after_pw_ok = ST_WRITE_CFG_REGS;
        CFG_READ_REGS: next_after_pw_ok = ST_READ_CFG_REGS;
        default:       next_after_pw_ok = ST_STOP;
        endcase
    default: next_after_pw_ok = ST_STOP;
    endcase
endfunction

// Initial defaults (MAME nvram_default)
initial begin
    rtr[0] = 8'h19; rtr[1] = 8'h55; rtr[2] = 8'hAA; rtr[3] = 8'h55;
    for (int i = 0; i < 8; i++) begin wpw[i] = 8'h00; rpw[i] = 8'h00; cpw[i] = 8'h00; cfg[i] = 8'h00; end
    for (int i = 0; i < 512; i++) data_mem[i] = 8'h00;
end

always_ff @(posedge clk) begin
    // Sequential 8-byte writeback progress
    if (wb_active) begin
        if (wb_idx == 3'd7) wb_active <= 1'b0;
        else wb_idx <= wb_idx + 3'd1;
    end

    // Image download (header bytes 0..35; data bytes 36..547 go via dm_we above)
    if (ld_we) begin
        if (ld_addr < 10'd4)       rtr[ld_addr[1:0]] <= ld_data;
        else if (ld_addr < 10'd12) wpw[3'(ld_addr - 10'd4)] <= ld_data;
        else if (ld_addr < 10'd20) rpw[3'(ld_addr - 10'd12)] <= ld_data;
        else if (ld_addr < 10'd28) cpw[3'(ld_addr - 10'd20)] <= ld_data;
        else if (ld_addr < 10'd36) cfg[3'(ld_addr - 10'd28)] <= ld_data;
    end

    if (reset) begin
        m_cs <= 1'b0; m_rst <= 1'b0; m_scl <= 1'b0; m_sdaw <= 1'b0; m_sdar <= 1'b0;
        m_state <= ST_STOP; m_shift <= 8'h00; m_bit <= 4'd0; m_byte <= 8'd0;
        m_cmd <= 8'h00; m_addr <= 8'h00; m_pw_ok <= 1'b0;
        wb_active <= 1'b0; wb_idx <= 3'd0; wb_base <= 9'd0;
        for (int i = 0; i < 8; i++) m_wbuf[i] <= 8'h00;
        for (int i = 0; i < 16; i++) m_pw_tmp[i] <= 8'h00;
    end else begin
        // 1. write_cs (sysreg_w[3] bit 6)
        if (cs_we) begin
            if (m_cs && !cs_in) begin
                m_state <= ST_STOP;
            end else if (!m_cs && cs_in) begin
                m_state <= ST_STOP;
                m_sdar  <= 1'b0;
            end
            m_cs <= cs_in;
        end

        // 2. write_rst, write_sda, write_scl (sysreg_w[4] bits 2, 1, 0)
        // Executed in MAME's exact order: rst -> sda -> scl
        if (io_we) begin
            logic       cur_cs, cur_scl, cur_sdaw;
            state_t     st;
            logic [7:0] sh, by, cmd_n, addr_n;
            logic [3:0] bi;
            logic       sdar_n, pw_ok_n;

            cur_cs   = cs_we ? cs_in : m_cs;
            cur_scl  = m_scl;
            cur_sdaw = m_sdaw;
            st       = m_state;
            sh       = m_shift;
            bi       = m_bit;
            by       = m_byte;
            cmd_n    = m_cmd;
            addr_n   = m_addr;
            sdar_n   = m_sdar;
            pw_ok_n  = m_pw_ok;

            // --- write_rst ---
            if (!m_rst && rst_in && !cur_cs) begin
                st = ST_RTR;
                bi = 4'd0;
                by = 8'd0;
            end

            // --- write_sda (START / STOP while cs==0 && scl==1) ---
            if (!cur_cs && cur_scl) begin
                if (!cur_sdaw && sda_in) begin
                    // STOP condition
                    st = ST_STOP;
                    sdar_n = 1'b0;
                end else if (cur_sdaw && !sda_in) begin
                    // START condition
                    case (st)
                    ST_STOP:      st = ST_LOAD_CMD;
                    ST_LOAD_PW:   ; // stay
                    ST_READ_DATA: st = ST_LOAD_ADDR;
                    default:      ;
                    endcase
                    bi = 4'd0;
                    by = 8'd0;
                    sh = 8'h00;
                    sdar_n = 1'b0;
                end
            end
            cur_sdaw = sda_in;

            // --- write_scl ---
            if (!cur_cs) begin
                if (st == ST_RTR) begin
                    if (cur_scl && !scl_in) begin
                        sdar_n = rtr[by[1:0]][bi[2:0]];
                        if (bi == 4'd7) begin
                            bi = 4'd0;
                            by = (by == 8'd3) ? 8'd0 : by + 8'd1;
                        end else begin
                            bi = bi + 4'd1;
                        end
                    end
                end else if (st == ST_READ_DATA || st == ST_READ_CFG_REGS) begin
                    if (!cur_scl && scl_in) begin
                        if (bi < 4'd8) begin
                            logic [7:0] rval;
                            if (bi == 4'd0) begin
                                // dm_q holds data_mem[data_off] from the previous clock
                                rval = (st == ST_READ_DATA) ? dm_q : cfg[by[2:0]];
                                sdar_n = rval[7];
                                sh = {rval[6:0], 1'b0};
                            end else begin
                                sdar_n = sh[7];
                                sh = {sh[6:0], 1'b0};
                            end
                            bi = bi + 4'd1;
                        end else begin
                            bi = 4'd0;
                            sdar_n = 1'b0;
                            if (!cur_sdaw) by = by + 8'd1; // ACK
                        end
                    end
                end else if (st != ST_STOP) begin
                    if (!cur_scl && scl_in) begin
                        if (bi < 4'd8) begin
                            sh = {sh[6:0], cur_sdaw};
                            bi = bi + 4'd1;
                        end else begin
                            sdar_n = 1'b0;
                            case (st)
                            ST_LOAD_CMD: begin
                                cmd_n = sh;
                                st = ST_LOAD_ADDR;
                            end
                            ST_LOAD_ADDR: begin
                                logic [3:0] bcr;
                                logic locked_all, locked_noncfg;
                                addr_n = sh;
                                locked_all    = cfg[2][2] && (cfg[3] == cfg[4]) && (cfg[2][7:6] == 2'b10);
                                locked_noncfg = cfg[2][2] && (cfg[3] == cfg[4]) && (cfg[2][7:6] != 2'b10);
                                bcr = addr_n[7] ? cfg[cmd_n[0]][7:4] : cfg[cmd_n[0]][3:0];

                                if (locked_all) begin
                                    st = ST_STOP; sdar_n = 1'b1; by = 8'd0;
                                end else if (cmd_n[7:5] == 3'b100) begin
                                    if (addr_n == CFG_RST_WPW || addr_n == CFG_RST_RPW ||
                                        addr_n == CFG_MASS_PROG || addr_n == CFG_MASS_ERASE) begin
                                        if (cfg[2][3]) cfg[4] <= 8'h00;
                                        st = next_after_pw_ok(cmd_n, addr_n);
                                    end else begin
                                        st = ST_LOAD_PW;
                                        by = 8'd0;
                                    end
                                end else if (locked_noncfg) begin
                                    st = ST_STOP; sdar_n = 1'b1; by = 8'd0;
                                end else if ((cmd_n[7:5] == 3'b001 && bcr[1] && bcr[0]) ||
                                             (cmd_n[7:5] == 3'b000 && bcr[1])) begin
                                    st = ST_STOP; sdar_n = 1'b1; by = 8'd0;
                                end else if ((cmd_n[7:5] == 3'b000 && !bcr[3]) ||
                                             (cmd_n[7:5] == 3'b001 && !bcr[2])) begin
                                    if (cfg[2][3]) cfg[4] <= 8'h00;
                                    st = next_after_pw_ok(cmd_n, addr_n);
                                    by = 8'd0;
                                end else begin
                                    st = ST_LOAD_PW;
                                    by = 8'd0;
                                end
                            end
                            ST_LOAD_PW: begin
                                m_wbuf[by[2:0]] <= sh;
                                if (by == 8'd7) begin
                                    logic ok;
                                    ok = (sh == pw_byte(cmd_n, addr_n, 3'd7));
                                    for (int k = 0; k < 7; k++)
                                        if (m_wbuf[k] != pw_byte(cmd_n, addr_n, 3'(k))) ok = 1'b0;
                                    pw_ok_n = ok;
                                    st = ST_VERIFY_PW;
                                    by = 8'd8;
                                    if (!ok && cfg[2][2]) cfg[4] <= cfg[4] + 8'd1;
                                end else begin
                                    by = by + 8'd1;
                                end
                            end
                            ST_VERIFY_PW: begin
                                if (sh == 8'hC0) begin
                                    if (pw_ok_n) begin
                                        if (cfg[2][3]) cfg[4] <= 8'h00;
                                        st = next_after_pw_ok(cmd_n, addr_n);
                                        by = 8'd0;
                                    end else begin
                                        sdar_n = 1'b1;
                                    end
                                end
                            end
                            ST_WRITE_DATA, ST_CFG_WRITE_DATA: begin
                                m_wbuf[by[2:0]] <= sh;
                                if (by == 8'd7) begin
                                    wb_active <= 1'b1;
                                    wb_idx    <= 3'd0;
                                    wb_base   <= {cmd_n[0], addr_n};
                                    by = 8'd0;
                                end else begin
                                    by = by + 8'd1;
                                end
                            end
                            ST_WRITE_CFG_REGS: begin
                                if (by < 8'd8) cfg[by[2:0]] <= sh;
                                by = (by == 8'd7) ? 8'd0 : by + 8'd1;
                            end
                            ST_PROG_WPW, ST_PROG_RPW, ST_PROG_CPW: begin
                                m_pw_tmp[by[3:0]] <= sh;
                                if (by == 8'd15) begin
                                    logic eq;
                                    eq = (m_pw_tmp[7] == sh);
                                    for (int k = 0; k < 7; k++)
                                        if (m_pw_tmp[k] != m_pw_tmp[k + 8]) eq = 1'b0;
                                    if (eq) begin
                                        for (int k = 0; k < 8; k++) begin
                                            if (st == ST_PROG_WPW)      wpw[k] <= m_pw_tmp[k];
                                            else if (st == ST_PROG_RPW) rpw[k] <= m_pw_tmp[k];
                                            else                        cpw[k] <= m_pw_tmp[k];
                                        end
                                    end else begin
                                        sdar_n = 1'b1;
                                    end
                                    by = 8'd0;
                                end else begin
                                    by = by + 8'd1;
                                end
                            end
                            ST_RST_PW: begin
                                for (int k = 0; k < 8; k++) begin
                                    if (addr_n == CFG_RST_WPW) wpw[k] <= 8'h00;
                                    else                       rpw[k] <= 8'h00;
                                end
                            end
                            default: ;
                            endcase
                            bi = 4'd0;
                            sh = 8'h00;
                        end
                    end
                end
            end

            m_rst   <= rst_in;
            m_sdaw  <= sda_in;
            m_scl   <= scl_in;
            m_state <= st;
            m_shift <= sh;
            m_bit   <= bi;
            m_byte  <= by;
            m_cmd   <= cmd_n;
            m_addr  <= addr_n;
            m_sdar  <= sdar_n;
            m_pw_ok <= pw_ok_n;
        end
    end
end

endmodule
