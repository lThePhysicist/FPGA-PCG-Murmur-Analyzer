`timescale 1ns / 1ps
// Basys3 top: PCG mic board (PMOD JB) -> murmur decision.
//   BTNU (start) : start measurement   BTNC : reset      SW0 : UART logging
//   IDLE -> IGNORE (2 s, place the stethoscope) -> MEASURE (8 s = N_MEASURE samples)
//        -> FLUSH (drain the pipeline) -> CLASSIFY -> DONE (result held)
//   LD0 measuring, LD1 logging on, LD2 Err, LD3 murmur, LD4 normal
//   LD5..LD7 last 3 valid results, LD8 majority vote (after N_VOTE measurements)
//   7-seg: PCG / -- / seconds left -> live BPM (b072) / UFUr | nor <-> BPM alternating / Err
// SAMPLE_DIV, SCK_HALF, UART_DIV and DEB can be reduced for simulation.
module pcg_top
    import pcg_params_pkg::*;
#(
    parameter int SAMPLE_DIV = CLK_HZ / FS,     // 50000
    parameter int SCK_HALF   = 100,             // 500 kHz SCK
    parameter int UART_DIV   = CLK_HZ / 115200, // 868
    parameter int DEB        = 1_000_000,       // 10 ms
    parameter int REFRESH_BITS = 17
)(
    input  logic       clk,
    input  logic       btn_reset,
    input  logic       btn_start,
    input  logic       sw_log,
    input  logic       miso,
    output logic       cs_n,
    output logic       sck,
    output logic       uart_txd,
    output logic       led_measuring,
    output logic       led_log,
    output logic       led_invalid,
    output logic       led_murmur,
    output logic       led_normal,
    output logic [2:0] led_hist,        // last 3 valid measurements (1 = murmur)
    output logic       led_vote,        // majority decision
    output logic [6:0] seg,
    output logic [3:0] an
);
    // ---- reset and buttons ----
    logic rst_lvl, rst_p, start_lvl, start_p;
    debounce #(.STABLE(DEB)) u_db_r (.clk, .btn(btn_reset), .level(rst_lvl), .pulse(rst_p));
    debounce #(.STABLE(DEB)) u_db_s (.clk, .btn(btn_start), .level(start_lvl), .pulse(start_p));
    logic [3:0] por = '1;                       // auto reset at power-up
    always_ff @(posedge clk) if (por != 0) por <= por - 1'b1;
    wire rst = rst_lvl | (por != 0);
    logic [1:0] sw_s;
    always_ff @(posedge clk) sw_s <= {sw_s[0], sw_log};

    // ---- ADC ----
    logic [11:0]        code;
    logic signed [15:0] sample;
    logic               adc_v;
    spi_adc_mcp3201 #(.SAMPLE_DIV(SAMPLE_DIV), .SCK_HALF(SCK_HALF)) u_adc (
        .clk, .rst, .miso, .cs_n, .sck, .code, .sample, .sample_valid(adc_v));

    // ---- state machine ----
    typedef enum logic [2:0] {IDLE, IGNORE, MEASURE, FLUSH, CLASSIFY, DONE} st_t;
    st_t st;
    logic [15:0] scnt;                          // sample counter
    logic [11:0] fcnt;
    logic        core_clr, core_busy, rec_valid, cls_start, cls_done, alarm, invalid, low_conf;
    logic [19:0] EsE, EdE, EsS, pkMean;
    logic [7:0]  nS, nD, nMur;
    logic [9:0]  bpm;
    logic        bpm_v;

    always_ff @(posedge clk) begin
        cls_start <= 1'b0;
        if (rst) begin
            st <= IDLE;  scnt <= '0;  fcnt <= '0;
        end else begin
            case (st)
                IDLE:    if (start_p) begin st <= IGNORE; scnt <= '0; end
                IGNORE:  if (adc_v) begin
                             if (scnt == IGNORE_S*FS - 1) begin st <= MEASURE; scnt <= '0; end
                             else scnt <= scnt + 1'b1;
                         end
                MEASURE: if (adc_v) begin
                             if (scnt == N_MEASURE - 1) begin st <= FLUSH; fcnt <= '0; end
                             scnt <= scnt + 1'b1;
                         end
                FLUSH:   begin                     // finish FIR/envelope/event processing of the last sample
                             fcnt <= fcnt + 1'b1;
                             if (fcnt == 12'hFFF && !core_busy) begin st <= CLASSIFY; cls_start <= 1'b1; end
                         end
                CLASSIFY: if (cls_done) st <= DONE;
                DONE:    if (start_p) begin st <= IGNORE; scnt <= '0; end
                default: st <= IDLE;
            endcase
        end
    end

    assign core_clr = rst | (st == IDLE) | (st == IGNORE);
    wire   core_in  = adc_v & (st == MEASURE);

    pcg_core u_core (
        .clk, .clr(core_clr), .sample_valid(core_in), .sample,
        .fir_s(), .fir_m(), .fir_valid(), .env_s(), .env_m(), .env_valid(),
        .ev_valid(), .ev_idx(), .ev_typ(), .ev_a(), .ev_b(),
        .res_valid(), .res_typ(), .res_mM(), .res_mS(),
        .EsE, .EdE, .EsS, .pkMean, .nS, .nD, .nMur, .nPk(), .bpm, .bpm_valid(bpm_v), .rec_valid, .busy(core_busy));

    tree_classifier u_cls (
        .clk, .rst(rst | (st == IGNORE)), .start(cls_start), .rec_valid,
        .EsE, .EdE, .EsS, .pkMean, .nS, .nMur,
        .done(cls_done), .alarm, .invalid, .low_conf);

    // ---- data logging (UART) ----
    data_logger #(.UART_DIV(UART_DIV)) u_log (
        .clk, .rst, .enable(sw_s[1]), .sample_valid(core_in), .code,
        .summary_start(cls_done), .v(rec_valid), .alarm,
        .EsE, .EdE, .EsS, .pkMean, .nS, .nD, .nMur, .tx(uart_txd));

    // ---- consecutive measurements on the same person: majority vote ----
    logic [2:0] hist;
    logic [1:0] nhist;
    always_ff @(posedge clk) begin
        if (rst) begin hist <= '0; nhist <= '0; end
        else if (cls_done && !invalid) begin
            hist  <= {hist[1:0], alarm};
            if (nhist != 2'd3) nhist <= nhist + 1'b1;
        end
    end
    wire [1:0] votes = hist[0] + hist[1] + hist[2];
    assign led_hist = hist & ((nhist == 0) ? 3'b000 : (nhist == 1) ? 3'b001 : (nhist == 2) ? 3'b011 : 3'b111);
    assign led_vote = (nhist >= N_VOTE) && (votes >= 2);

    // ---- display ----
    wire done = (st == DONE);
    assign led_measuring = (st == IGNORE) | (st == MEASURE);
    assign led_log       = sw_s[1];
    assign led_invalid   = done & (invalid | low_conf);   // low_conf: result shown, LD2 = low confidence
    assign led_murmur    = done & ~invalid &  alarm;
    assign led_normal    = done & ~invalid & ~alarm;

    logic [2:0] mode;
    logic       bpm_seen;                   // at least one BPM computed in this measurement
    logic [27:0] alt_cnt = '0;              // DONE: alternate result <-> BPM (~1.3 s)
    always_ff @(posedge clk) begin
        alt_cnt <= alt_cnt + 1'b1;
        if (core_clr) bpm_seen <= 1'b0; else if (bpm_v) bpm_seen <= 1'b1;
    end
    wire alt = alt_cnt[REFRESH_BITS + 10];
    logic [7:0]  secs;
    logic [15:0] sec_div;
    always_ff @(posedge clk) begin          // seconds left in the measurement (no divider)
        if (st != MEASURE) begin secs <= 8'(N_MEASURE / FS); sec_div <= '0; end
        else if (adc_v) begin
            if (sec_div == FS - 1) begin sec_div <= '0; if (secs != 0) secs <= secs - 1'b1; end
            else sec_div <= sec_div + 1'b1;
        end
    end
    always_comb begin
        case (st)
            IDLE:            mode = 3'd0;
            IGNORE:          mode = 3'd1;
            MEASURE:         mode = bpm_seen ? 3'd6 : 3'd2;
            DONE:            mode = invalid ? 3'd5 : ((alt && bpm_seen) ? 3'd6 : (alarm ? 3'd3 : 3'd4));
            default:         mode = 3'd2;
        endcase
    end
    seg7_display #(.REFRESH_BITS(REFRESH_BITS)) u_seg (.clk, .mode, .seconds(secs), .bpm, .seg, .an);
endmodule
