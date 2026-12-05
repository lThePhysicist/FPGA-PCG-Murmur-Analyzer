`timescale 1ns / 1ps
// Decision tree walker. The tree table comes from MATLAB via pcg_params_pkg
// (TREE_FEAT/K/LEFT/RIGHT/CLS); retraining does NOT touch this file.
// Node test (no divide):  num * 2^THR_FRAC < den * K   -> left, else right
// Features: 1 R_sd=EsE/EdE  2 R_sp=EsE/pkMean  3 R_ss=EsE/EsS  4 R_mf=nMur/nS
// FALLBACK=1 (pcg_params_pkg): with poor segmentation, still decide if EdE and pkMean > 0
// and raise low_conf (same as pcg_tree_predict with P.fallback_invalid).
module tree_classifier
    import pcg_params_pkg::*;
#(
    parameter int ENV_BITS = 20
)(
    input  logic                clk,
    input  logic                rst,
    input  logic                start,
    input  logic                rec_valid,     // enough segments?
    input  logic [ENV_BITS-1:0] EsE, EdE, EsS, pkMean,
    input  logic [7:0]          nS, nMur,
    output logic                done,
    output logic                alarm,         // 1 = murmur
    output logic                invalid,       // 1 = not enough data ("Err")
    output logic                low_conf       // 1 = decided, but segmentation was poor
);
    localparam int NW = $clog2(TREE_N + 1);
    logic [NW-1:0] node;
    logic          run, ph;          // ph: 0 = register products, 1 = compare
    logic [ENV_BITS-1:0] num, den;

    always_comb begin
        case (TREE_FEAT[node])
            1:       begin num = EsE;                 den = EdE;               end
            2:       begin num = EsE;                 den = pkMean;            end
            3:       begin num = EsE;                 den = EsS;               end
            4:       begin num = ENV_BITS'(nMur);     den = ENV_BITS'(nS);     end
            default: begin num = '0;                  den = '0;                end
        endcase
    end

    logic [63:0] lhs, rhs;

    always_ff @(posedge clk) begin
        done <= 1'b0;
        if (rst) begin
            run <= 1'b0; ph <= 1'b0; node <= '0; alarm <= 1'b0; invalid <= 1'b0; low_conf <= 1'b0;
        end else if (start) begin
            alarm <= 1'b0;
            if (!rec_valid && !(FALLBACK != 0 && EdE != '0 && pkMean != '0)) begin
                invalid <= 1'b1;  low_conf <= 1'b0;  done <= 1'b1;
            end else begin
                invalid <= 1'b0;  low_conf <= !rec_valid;
                node <= '0;  run <= 1'b1;  ph <= 1'b0;
            end
        end else if (run) begin
            if (TREE_FEAT[node] == 0) begin
                alarm <= TREE_CLS[node][0];
                run <= 1'b0;  done <= 1'b1;
            end else if (!ph) begin
                lhs <= 64'(num) << THR_FRAC;
                rhs <= 64'(den) * 64'(TREE_K[node]);
                ph  <= 1'b1;
            end else begin
                node <= (lhs < rhs) ? NW'(TREE_LEFT[node]) : NW'(TREE_RIGHT[node]);
                ph   <= 1'b0;
            end
        end
    end
endmodule
