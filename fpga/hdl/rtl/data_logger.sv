`timescale 1ns / 1ps
// Data logger: streams every ADC code to the PC over UART during a measurement,
// then appends the feature line as ASCII.
//   Sample : 2 bytes  [1 0 k11..k6] [0 0 k5..k0]   (12-bit raw code, first byte bit7=1)
//   End    : 0xFF 0xFF                             (never appears in sample bytes)
//   Summary: "F,v,EsE,EdE,EsS,pkMean,nS,nD,nMur,a\r\n"  (hex fields)
// PC side: MATLAB lib/board/pcg_uart_capture.m
module data_logger #(
    parameter int UART_DIV = 868
)(
    input  logic        clk,
    input  logic        rst,
    input  logic        enable,          // SW0
    input  logic        sample_valid,    // sample during measurement
    input  logic [11:0] code,
    input  logic        summary_start,   // decision ready
    input  logic        v, alarm,
    input  logic [19:0] EsE, EdE, EsS, pkMean,
    input  logic [7:0]  nS, nD, nMur,
    output logic        tx
);
    // ---- 32-byte FIFO ----
    logic [7:0] fifo [0:31];
    logic [5:0] wp, rp;                  // 6 bits: tells full from empty
    wire  [5:0] used = wp - rp;

    // ---- summary message ----
    localparam int ML = 44;
    logic [7:0] msg [0:ML-1];
    logic [5:0] mi;
    logic       msending;

    function automatic logic [7:0] hx(input logic [3:0] n);
        return (n < 10) ? 8'h30 + n : 8'h41 + (n - 10);
    endfunction

    logic       ustart, ubusy;
    logic [7:0] udata;
    uart_tx #(.DIV(UART_DIV)) u_tx (.clk, .rst, .start(ustart), .data(udata), .tx, .busy(ubusy));

    always_ff @(posedge clk) begin
        ustart <= 1'b0;
        if (rst) begin
            wp <= '0; rp <= '0; msending <= 1'b0; mi <= '0;
        end else begin
            // write
            if (enable && sample_valid && used <= 6'd30) begin
                fifo[wp[4:0]]          <= {2'b10, code[11:6]};
                fifo[5'(wp[4:0] + 1)] <= {2'b00, code[5:0]};
                wp <= wp + 2'd2;
            end
            if (enable && summary_start && !msending) begin
                msg[0]  <= 8'hFF;  msg[1] <= 8'hFF;  msg[2] <= "F";  msg[3] <= ",";
                msg[4]  <= hx({3'b0, v});            msg[5] <= ",";
                for (int i = 0; i < 5; i++) msg[6+i]  <= hx(EsE[19-4*i -: 4]);   msg[11] <= ",";
                for (int i = 0; i < 5; i++) msg[12+i] <= hx(EdE[19-4*i -: 4]);   msg[17] <= ",";
                for (int i = 0; i < 5; i++) msg[18+i] <= hx(EsS[19-4*i -: 4]);   msg[23] <= ",";
                for (int i = 0; i < 5; i++) msg[24+i] <= hx(pkMean[19-4*i -: 4]); msg[29] <= ",";
                msg[30] <= hx(nS[7:4]);   msg[31] <= hx(nS[3:0]);   msg[32] <= ",";
                msg[33] <= hx(nD[7:4]);   msg[34] <= hx(nD[3:0]);   msg[35] <= ",";
                msg[36] <= hx(nMur[7:4]); msg[37] <= hx(nMur[3:0]); msg[38] <= ",";
                msg[39] <= hx({3'b0, alarm});
                msg[40] <= 8'h0D;  msg[41] <= 8'h0A;  msg[42] <= 8'h0D;  msg[43] <= 8'h0A;
                msending <= 1'b1;  mi <= '0;
            end
            // read / send (FIFO first, then summary)
            if (!ubusy && !ustart) begin
                if (wp != rp) begin
                    udata <= fifo[rp[4:0]];  rp <= rp + 1'b1;  ustart <= 1'b1;
                end else if (msending) begin
                    udata <= msg[mi];  ustart <= 1'b1;
                    if (mi == ML-1) msending <= 1'b0; else mi <= mi + 1'b1;
                end
            end
        end
    end
endmodule
