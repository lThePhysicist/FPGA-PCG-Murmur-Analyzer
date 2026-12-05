`timescale 1ns / 1ps
// Heart rate (BPM) from the sum (gap_sum, samples) and count (gap_cnt) of the
// intervals between consecutive S1/S2 peaks. Two intervals (systole + diastole) = one beat:
//   BPM = floor( (60*FS/2) * gap_cnt / gap_sum )     same as pcg_chain.m
// Recomputed on every new peak (ev_valid), so the 7-seg shows it live.
// 32-cycle restoring divider; peaks are >= 0.3 s apart so this is plenty.
module bpm_calc
    import pcg_params_pkg::*;
(
    input  logic        clk,
    input  logic        rst,
    input  logic        ev_valid,      // peak_track: new peak (gap_sum/gap_cnt updated)
    input  logic [31:0] gap_sum,
    input  logic [15:0] gap_cnt,
    output logic [9:0]  bpm,           // 0 = not available yet
    output logic        bpm_valid
);
    localparam int K = 60 * FS / 2;    // 60000 @ 2 kHz

    logic [31:0] num, den, rem, quo;
    logic [5:0]  cnt;
    logic        busy;

    wire [31:0] rem_sh = {rem[30:0], num[31]};
    wire        ge     = rem_sh >= den;

    always_ff @(posedge clk) begin
        if (rst) begin
            busy <= 1'b0; bpm <= '0; bpm_valid <= 1'b0; cnt <= '0;
        end else if (!busy) begin
            if (ev_valid && gap_cnt >= 2 && gap_sum != 0) begin
                num <= K * gap_cnt;  den <= gap_sum;
                rem <= '0; quo <= '0; cnt <= '0; busy <= 1'b1;
            end
        end else begin
            rem <= ge ? rem_sh - den : rem_sh;
            quo <= {quo[30:0], ge};
            num <= num << 1;
            cnt <= cnt + 1'b1;
            if (cnt == 31) begin
                busy <= 1'b0;
                bpm <= ({quo[30:0], ge} > 999) ? 10'd999 : 10'({quo[30:0], ge});
                bpm_valid <= 1'b1;
            end
        end
    end
endmodule
