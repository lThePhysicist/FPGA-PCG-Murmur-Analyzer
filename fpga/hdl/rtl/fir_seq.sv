`timescale 1ns / 1ps
// Serial (single multiplier) FIR filter.  MATLAB: y = floor( filter(q,1,x) / 2^SHIFT )
//  * Circular sample buffer, TAPS-cycle multiply-accumulate on each new sample
//  * 2-stage pipeline: register operands -> multiply-accumulate
//  * Q15 taps from COEF_FILE (.mem, written by MATLAB pcg_export_hardware)
module fir_seq #(
    parameter int    TAPS      = 129,
    parameter int    DIN_W     = 16,
    parameter int    COEF_W    = 16,
    parameter int    ACC_W     = 32,
    parameter int    SHIFT     = 12,
    parameter int    DOUT_W    = 20,
    parameter string COEF_FILE = "coeffs_s.mem"
)(
    input  logic                     clk,
    input  logic                     rst,
    input  logic                     valid_in,
    input  logic signed [DIN_W-1:0]  data_in,
    output logic signed [DOUT_W-1:0] data_out,
    output logic                     valid_out,
    output logic                     busy
);
    localparam int AW = $clog2(TAPS);

    logic signed [COEF_W-1:0] coeffs [0:TAPS-1];
    logic signed [DIN_W-1:0]  mem    [0:TAPS-1];

    initial begin
        $readmemh(COEF_FILE, coeffs);
        for (int i = 0; i < TAPS; i++) mem[i] = '0;
    end

    logic [AW-1:0] wr_ptr, rd_ptr, cnt, acnt;
    logic          issuing, v_q;
    logic [AW:0]   nfill;          // samples received (saturating): treat stale buffer as zero
    logic signed [DIN_W-1:0]        s_q;
    logic signed [COEF_W-1:0]       c_q;
    logic signed [DIN_W+COEF_W-1:0] prod;
    logic signed [ACC_W-1:0]        acc, acc_n;

    assign prod  = s_q * c_q;
    assign acc_n = acc + prod;

    always_ff @(posedge clk) begin
        valid_out <= 1'b0;
        v_q       <= 1'b0;
        if (rst) begin
            wr_ptr <= '0; rd_ptr <= '0; cnt <= '0; acnt <= '0;
            busy <= 1'b0; issuing <= 1'b0; acc <= '0; data_out <= '0;
            nfill <= '0;
        end else begin
            if (!busy && valid_in) begin
                mem[wr_ptr] <= data_in;
                rd_ptr <= wr_ptr;                          // newest sample = h[0]
                wr_ptr <= (wr_ptr == TAPS-1) ? '0 : wr_ptr + 1'b1;
                cnt <= '0; acnt <= '0; acc <= '0;
                busy <= 1'b1; issuing <= 1'b1;
                if (nfill != TAPS) nfill <= nfill + 1'b1;
            end
            if (issuing) begin
                s_q <= ({1'b0, cnt} < nfill) ? mem[rd_ptr] : '0;   // samples before start = 0 (like MATLAB filter)
                c_q <= coeffs[cnt];
                v_q <= 1'b1;
                rd_ptr <= (rd_ptr == 0) ? AW'(TAPS-1) : rd_ptr - 1'b1;
                if (cnt == TAPS-1) issuing <= 1'b0; else cnt <= cnt + 1'b1;
            end
            if (v_q) begin
                if (acnt == TAPS-1) begin
                    data_out  <= DOUT_W'(acc_n >>> SHIFT);   // arithmetic shift = floor
                    valid_out <= 1'b1;
                    busy      <= 1'b0;
                end else begin
                    acc  <= acc_n;
                    acnt <= acnt + 1'b1;
                end
            end
        end
    end
endmodule
