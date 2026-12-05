`timescale 1ns / 1ps
// Signal-processing core: samples in, features out. Independent of SPI/UART;
// tb_pcg_core tests this module directly against the MATLAB golden vectors.
//   sample -> fir_seq x2 -> env_ma x2 -> peak_track (S band) -> feature_acc
module pcg_core
    import pcg_params_pkg::*;
#(
    parameter string COEF_S = "coeffs_s.mem",
    parameter string COEF_M = "coeffs_m.mem"
)(
    input  logic               clk,
    input  logic               clr,           // clear all state before a new measurement
    input  logic               sample_valid,
    input  logic signed [15:0] sample,
    // internal signals (for test)
    output logic signed [19:0] fir_s, fir_m,
    output logic               fir_valid,
    output logic [19:0]        env_s, env_m,
    output logic               env_valid,
    output logic               ev_valid,
    output logic [15:0]        ev_idx,
    output logic [1:0]         ev_typ,
    output logic [15:0]        ev_a, ev_b,
    output logic               res_valid,
    output logic [1:0]         res_typ,
    output logic [19:0]        res_mM, res_mS,
    // record features
    output logic [19:0]        EsE, EdE, EsS, pkMean,
    output logic [7:0]         nS, nD, nMur,
    output logic [15:0]        nPk,
    output logic [9:0]         bpm,           // heart rate (live)
    output logic               bpm_valid,
    output logic               rec_valid,
    output logic               busy
);
    logic fs_v, fm_v, es_v, em_v, bs, bm, bf;
    logic [31:0] gap_sum;
    logic [15:0] gap_cnt;

    fir_seq #(.TAPS(TAPS), .SHIFT(FIR_SHIFT), .COEF_FILE(COEF_S)) u_fir_s (
        .clk, .rst(clr), .valid_in(sample_valid), .data_in(sample),
        .data_out(fir_s), .valid_out(fs_v), .busy(bs));
    fir_seq #(.TAPS(TAPS), .SHIFT(FIR_SHIFT), .COEF_FILE(COEF_M)) u_fir_m (
        .clk, .rst(clr), .valid_in(sample_valid), .data_in(sample),
        .data_out(fir_m), .valid_out(fm_v), .busy(bm));

    env_ma #(.W(ENV_W), .SHIFT(ENV_SHIFT)) u_env_s (
        .clk, .rst(clr), .valid_in(fs_v), .data_in(fir_s), .data_out(env_s), .valid_out(es_v));
    env_ma #(.W(ENV_W), .SHIFT(ENV_SHIFT)) u_env_m (
        .clk, .rst(clr), .valid_in(fm_v), .data_in(fir_m), .data_out(env_m), .valid_out(em_v));

    assign fir_valid = fs_v;
    assign env_valid = es_v;

    peak_track u_peak (
        .clk, .rst(clr), .valid_in(es_v), .env_in(env_s),
        .ev_valid, .ev_idx, .ev_typ, .ev_a, .ev_b, .pk_mean(pkMean), .n_peaks(nPk),
        .gap_sum_o(gap_sum), .gap_cnt_o(gap_cnt));

    bpm_calc u_bpm (.clk, .rst(clr), .ev_valid, .gap_sum, .gap_cnt, .bpm, .bpm_valid);

    feature_acc u_feat (
        .clk, .rst(clr), .env_valid(es_v), .env_s(env_s), .env_m(env_m),
        .ev_valid, .ev_typ, .ev_a, .ev_b,
        .res_valid, .res_typ, .res_mM, .res_mS,
        .EsE, .EdE, .EsS, .nS, .nD, .nMur, .busy(bf));

    assign rec_valid = (nS >= MINSYS) && (nD >= MINDIA);
    assign busy = bs | bm | bf;

    // both FIRs have the same latency -> envelopes must arrive in the same cycle
    // synthesis translate_off
    always @(posedge clk) if (es_v !== em_v) $error("pcg_core: env_s/env_m out of alignment");
    // synthesis translate_on
endmodule
