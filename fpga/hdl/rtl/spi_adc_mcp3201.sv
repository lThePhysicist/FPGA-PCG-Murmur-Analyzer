`timescale 1ns / 1ps
// MCP3201 12-bit SPI ADC reader (datasheet DS21290F, section 5).
//  * One conversion every SAMPLE_DIV clocks (100 MHz / 50000 = 2 kHz)
//  * SCK = CLK / (2*SCK_HALF)  -> 100 MHz / 200 = 500 kHz
//    (fCLK limits: 0.8 MHz at 2.7 V, 1.6 MHz at 5 V; 500 kHz is safe at 3.3 V)
//  * The ADC changes data on the falling edge, we sample on the rising edge.
//    16 rising edges: [15:14] Hi-Z, [13] null bit, [12:1] B11..B0, [0] B1 (LSB-first)
//  * On the board IN- = GND and the signal sits on a 1.65 V virtual ground -> silence = 2048.
//    sample = code - 2048  (zero-centred, [-2048, 2047])
module spi_adc_mcp3201 #(
    parameter int SAMPLE_DIV = 50000,
    parameter int SCK_HALF   = 100
)(
    input  logic               clk,
    input  logic               rst,
    input  logic               miso,
    output logic               cs_n,
    output logic               sck,
    output logic [11:0]        code,
    output logic signed [15:0] sample,
    output logic               sample_valid
);
    logic [$clog2(SAMPLE_DIV)-1:0] div_cnt;
    logic                          tick;
    logic [$clog2(SCK_HALF+1)-1:0] hcnt;
    logic [4:0]                    bitc;
    logic [15:0]                   sh;
    logic [1:0]                    miso_s;     // 2 FF senkronizor

    typedef enum logic [1:0] {IDLE, LOW, HIGH, DONE} st_t;
    st_t st;

    always_ff @(posedge clk) begin
        miso_s <= {miso_s[0], miso};
        if (rst) begin
            div_cnt <= '0;  tick <= 1'b0;
        end else begin
            tick <= (div_cnt == SAMPLE_DIV - 1);
            div_cnt <= (div_cnt == SAMPLE_DIV - 1) ? '0 : div_cnt + 1'b1;
        end
    end

    always_ff @(posedge clk) begin
        sample_valid <= 1'b0;
        if (rst) begin
            st <= IDLE;  cs_n <= 1'b1;  sck <= 1'b0;  hcnt <= '0;  bitc <= '0;
            sh <= '0;  code <= 12'd2048;  sample <= '0;
        end else begin
            case (st)
                IDLE: begin
                    cs_n <= 1'b1;  sck <= 1'b0;
                    if (tick) begin
                        cs_n <= 1'b0;  hcnt <= '0;  bitc <= '0;  st <= LOW;
                    end
                end
                LOW: begin                         // SCK=0 half period (incl. tSUCS)
                    if (hcnt == SCK_HALF - 1) begin
                        hcnt <= '0;  sck <= 1'b1;
                        sh <= {sh[14:0], miso_s[1]};
                        st <= HIGH;
                    end else hcnt <= hcnt + 1'b1;
                end
                HIGH: begin
                    if (hcnt == SCK_HALF - 1) begin
                        hcnt <= '0;  sck <= 1'b0;
                        if (bitc == 5'd15) st <= DONE;
                        else begin bitc <= bitc + 1'b1; st <= LOW; end
                    end else hcnt <= hcnt + 1'b1;
                end
                DONE: begin
                    cs_n <= 1'b1;
                    code <= sh[12:1];
                    sample <= $signed({4'b0, sh[12:1]}) - 16'sd2048;
                    sample_valid <= 1'b1;
                    st <= IDLE;
                end
            endcase
        end
    end
endmodule
