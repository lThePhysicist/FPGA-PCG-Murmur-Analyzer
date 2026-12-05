`timescale 1ns / 1ps
// Envelope: sum of |x| over the last W samples, >> SHIFT.  MATLAB: floor(filter(ones(W,1),1,|y|)/2^SHIFT)
// Circular buffer: sum <- sum + |new| - |oldest|  (2 ops per sample)
module env_ma #(
    parameter int W      = 100,
    parameter int DIN_W  = 20,
    parameter int SUM_W  = 28,
    parameter int SHIFT  = 4,
    parameter int DOUT_W = 20
)(
    input  logic                    clk,
    input  logic                    rst,
    input  logic                    valid_in,
    input  logic signed [DIN_W-1:0] data_in,
    output logic [DOUT_W-1:0]       data_out,
    output logic                    valid_out
);
    localparam int PW = $clog2(W);
    logic [DIN_W-1:0] absbuf [0:W-1];
    logic [PW-1:0]    ptr;
    logic [SUM_W-1:0] sum, new_sum;
    logic [DIN_W-1:0] abs_in, abs_q, old_q;
    logic [PW:0]      nfill;
    logic             v_q;

    assign abs_in  = data_in[DIN_W-1] ? DIN_W'(-data_in) : DIN_W'(data_in);
    assign new_sum = sum + abs_q - old_q;

    // stage 1: register |x| and the sample from W ago (old = 0 until the buffer fills)
    // stage 2: sum <- sum + |new| - |old|
    always_ff @(posedge clk) begin
        valid_out <= 1'b0;
        v_q <= 1'b0;
        if (rst) begin
            ptr <= '0;  sum <= '0;  data_out <= '0;  nfill <= '0;
        end else begin
            if (valid_in) begin
                abs_q <= abs_in;
                old_q <= (nfill == W) ? absbuf[ptr] : '0;
                absbuf[ptr] <= abs_in;
                ptr <= (ptr == W-1) ? '0 : ptr + 1'b1;
                if (nfill != W) nfill <= nfill + 1'b1;
                v_q <= 1'b1;
            end
            if (v_q) begin
                sum <= new_sum;
                data_out <= DOUT_W'(new_sum >> SHIFT);
                valid_out <= 1'b1;
            end
        end
    end
endmodule
