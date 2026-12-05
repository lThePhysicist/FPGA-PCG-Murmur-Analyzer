`timescale 1ns / 1ps
// S1/S2 peak tracking and systole/diastole event generation (on the S1/S2 band envelope).
// Cycle-accurate hardware version of the loop in pcg_chain.m.
//   pkref <- max(e, pkref - pkref>>DECSHIFT)          decaying peak reference
//   thr    = pkref*THRNUM >> THRSHIFT                  adaptive threshold (~0.41)
//   e > thr  : candidate peak;  e <= thr : peak confirmed (>= M samples after the previous one)
//   gap < mean gap -> systole (no divide: gap*gapCnt < gapSum)
module peak_track
    import pcg_params_pkg::*;
#(
    parameter int ENV_BITS = 20,
    parameter int IDX_W    = 16
)(
    input  logic                clk,
    input  logic                rst,
    input  logic                valid_in,
    input  logic [ENV_BITS-1:0] env_in,
    output logic                ev_valid,
    output logic [IDX_W-1:0]    ev_idx,
    output logic [1:0]          ev_typ,      // 0 no window, 1 systole, 2 diastole
    output logic [IDX_W-1:0]    ev_a,
    output logic [IDX_W-1:0]    ev_b,
    output logic [ENV_BITS-1:0] pk_mean,     // exponential average of S1/S2 peak values
    output logic [15:0]         n_peaks,
    output logic [31:0]         gap_sum_o,   // for bpm_calc
    output logic [15:0]         gap_cnt_o
);
    logic [IDX_W-1:0]    kcnt, candIdx, lastIdx;
    logic [ENV_BITS-1:0] pkref, candVal;
    logic                inCand, havePk;
    logic [31:0]         gapSum;
    logic [15:0]         gapCnt;

    // 2 stages: stage 1 updates pkref and registers the products, stage 2 compares/decides
    logic                v1;
    logic [ENV_BITS-1:0] e_q;
    logic [IDX_W-1:0]    k;
    logic [47:0]         gxc;
    wire [ENV_BITS-1:0] decayed = pkref - (pkref >> DECSHIFT);
    wire [ENV_BITS-1:0] pkref_n = (env_in > decayed) ? env_in : decayed;
    wire [ENV_BITS+7:0] thr     = (pkref * THRNUM) >> THRSHIFT;      // pkref as updated in stage 1

    wire [IDX_W-1:0] gap   = candIdx - lastIdx;
    wire [IDX_W-1:0] a_w   = lastIdx + MARG;
    wire [IDX_W-1:0] b_w   = candIdx - MARG;
    wire             isSys = (gapCnt == 0) ? (gap < SPLIT0) : (gxc < gapSum);

    logic [1:0] typ_w;
    always_comb begin
        typ_w = 2'd0;
        if (lastIdx != 0 && (b_w - a_w) >= MINLEN) begin
            if (isSys && gap >= SYSMIN && gap <= SYSMAX) typ_w = 2'd1;
            else if (!isSys && gap <= DIAMAX)            typ_w = 2'd2;
        end
    end

    wire signed [ENV_BITS:0] diff    = $signed({1'b0, candVal}) - $signed({1'b0, pk_mean});
    wire signed [ENV_BITS:0] diff_sh = diff >>> PKSHIFT;
    wire [ENV_BITS-1:0]      pk_n    = havePk ? ENV_BITS'(pk_mean + diff_sh[ENV_BITS-1:0]) : candVal;

    always_ff @(posedge clk) begin
        ev_valid <= 1'b0;
        if (rst) begin
            kcnt <= '0; pkref <= '0; candVal <= '0; candIdx <= '0; lastIdx <= '0;
            inCand <= 1'b0; havePk <= 1'b0; pk_mean <= '0; gapSum <= '0; gapCnt <= '0;
            ev_idx <= '0; ev_typ <= '0; ev_a <= '0; ev_b <= '0; n_peaks <= '0;
            v1 <= 1'b0;
        end else begin
          v1 <= 1'b0;
          if (valid_in) begin
            kcnt  <= kcnt + 1'b1;
            k     <= kcnt + 1'b1;
            e_q   <= env_in;
            pkref <= pkref_n;
            gxc   <= gap * gapCnt;
            v1    <= 1'b1;
          end
          if (v1) begin
            if (k > SKIP) begin
                if (e_q > thr) begin
                    if (!inCand || e_q > candVal) begin
                        candVal <= e_q;  candIdx <= k;
                    end
                    inCand <= 1'b1;
                end else if (inCand) begin
                    inCand <= 1'b0;
                    if (lastIdx == 0 || gap >= M) begin
                        havePk  <= 1'b1;
                        pk_mean <= pk_n;
                        n_peaks <= n_peaks + 1'b1;
                        lastIdx <= candIdx;
                        if (lastIdx != 0) begin
                            gapSum <= gapSum + gap;
                            gapCnt <= gapCnt + 1'b1;
                        end
                        ev_valid <= 1'b1;
                        ev_idx   <= candIdx;
                        ev_typ   <= typ_w;
                        ev_a     <= (lastIdx != 0) ? a_w : '0;
                        ev_b     <= (lastIdx != 0) ? b_w : '0;
                    end
                end
            end
          end
        end
    end
    assign gap_sum_o = gapSum;
    assign gap_cnt_o = gapCnt;
endmodule
