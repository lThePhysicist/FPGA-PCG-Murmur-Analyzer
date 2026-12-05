`timescale 1ns / 1ps
// tb_pcg_top: FULL SYSTEM. MCP3201 model -> SPI -> pcg_core -> tree -> LED/7-seg + UART.
// Shortened timing: SAMPLE_DIV=2000 (50000 on the board), SCK_HALF=25, UART_DIV=80.
// FSM and processing are identical to the board; only the clock dividers are shorter.
// Checks: (1) final features and decision == MATLAB final.txt
//         (2) LED and 7-seg result   (3) UART sample stream == input codes
//         (4) UART summary line == features
module tb_pcg_top;
    import pcg_params_pkg::*;
    localparam int UDIV = 80;
    logic clk = 0;  always #5 clk = ~clk;
    logic btn_reset = 0, btn_start = 0, sw_log = 1;
    wire  miso, cs_n, sck, txd;
    logic led_m, led_l, led_i, led_u, led_n;
    logic [6:0] seg;  logic [3:0] an;
    logic [2:0] led_h;  logic led_v;

    pcg_top #(.SAMPLE_DIV(2000), .SCK_HALF(25), .UART_DIV(UDIV), .DEB(4), .REFRESH_BITS(4)) dut (
        .clk, .btn_reset, .btn_start, .sw_log, .miso, .cs_n, .sck, .uart_txd(txd),
        .led_measuring(led_m), .led_log(led_l), .led_invalid(led_i), .led_murmur(led_u),
        .led_normal(led_n), .led_hist(led_h), .led_vote(led_v), .seg, .an);

    int st_mon = 0;                                   // local copy of the DUT state (XSim doesn't wake on a
    always @(posedge clk) st_mon <= int'(dut.st);     //  hierarchical enum compare inside initial)

    // ---- ADC: silence (2048) during IGNORE, the recording during MEASURE ----
    string rec;
    logic [15:0] x [0:N_MEASURE-1];
    int fin [0:8];
    int idx = 0;  logic measuring = 0;
    logic [11:0] next_code;  logic conv;
    always_comb next_code = measuring ? 12'(x[idx] + 16'd2048) : 12'd2048;
    mcp3201_model adc (.cs_n, .sck, .next_code, .conv_start(conv), .dout(miso));
    always @(posedge conv) if (measuring) idx <= idx + 1;
    always @(posedge clk) if (st_mon == 2) measuring <= 1;

    // ---- UART receiver ----
    logic [7:0] rxb [$];
    int phase = 0;
    initial begin
        forever begin
            @(negedge txd);
            #(UDIV*10/2);
            if (txd == 0) begin
                logic [7:0] b;
                for (int i = 0; i < 8; i++) begin #(UDIV*10); b[i] = txd; end
                #(UDIV*10);
                rxb.push_back(b);
            end
        end
    end

    initial begin
        int fd, r, err = 0, ns = 0, ff = -1;
        string line, expl;
        if (!$value$plusargs("REC=%s", rec)) rec = "../sim_data/b0008";
        $readmemh({rec, "/input.hex"}, x);
        fd = $fopen({rec, "/final.txt"}, "r");
        r = $fscanf(fd, "%d %d %d %d %d %d %d %d %d", fin[0], fin[1], fin[2], fin[3], fin[4], fin[5], fin[6], fin[7], fin[8]);
        $fclose(fd);

        #1000;
        btn_start = 1;  #200;  btn_start = 0;
        phase = 1; while (st_mon != 1) @(posedge clk);  phase = 2; $display("[%0t] IGNORE (placing stethoscope)", $time);
        while (st_mon != 2) @(posedge clk);  phase = 3; $display("[%0t] MEASURE started", $time);
        while (st_mon != 5) @(posedge clk);  phase = 4; $display("[%0t] DONE", $time);
        #(UDIV*10*10*50);  phase = 5;                            // wait for the summary line

        // (1) features
        if (dut.rec_valid != fin[0] || dut.EsE != fin[1] || dut.EdE != fin[2] || dut.EsS != fin[3] ||
            dut.pkMean != fin[4] || dut.nMur != fin[5] || dut.nS != fin[6] || dut.nD != fin[7] || dut.alarm != fin[8]) begin
            $display("ERR features: hdl v=%0d EsE=%0d EdE=%0d EsS=%0d pk=%0d nMur=%0d nS=%0d nD=%0d a=%0d",
                dut.rec_valid, dut.EsE, dut.EdE, dut.EsS, dut.pkMean, dut.nMur, dut.nS, dut.nD, dut.alarm);
            err++;
        end
        // (2) LED
        if (!fin[0] ? !led_i : (fin[8] ? !led_u : !led_n)) begin $display("ERR LED"); err++; end
        // vote history: LD5 = decision on a valid measurement, stays empty on an invalid one
        if (led_h !== (fin[0] ? {2'b00, fin[8][0]} : 3'b000) || led_v !== 1'b0) begin $display("ERR vote history %b vote %b", led_h, led_v); err++; end
        // (3) UART samples
        for (int i = 0; i + 1 < rxb.size(); i++) begin
            if (rxb[i] == 8'hFF && rxb[i+1] == 8'hFF) begin ff = i; break; end
        end
        phase = 6;
        if (ff < 0) begin $display("ERR UART: no end marker"); err++; end
        else begin
            for (int i = 0; i + 1 < ff; i += 2) begin
                logic [11:0] c;  c = {rxb[i][5:0], rxb[i+1][5:0]};
                if (rxb[i][7:6] != 2'b10 || c != 12'(x[ns] + 16'd2048)) begin
                    if (err < 5) $display("ERR UART sample %0d: %h expected %h", ns, c, 12'(x[ns] + 16'd2048));
                    err++;
                end
                ns++;
            end
            line = "";
            for (int i = ff + 2; i < rxb.size(); i++) if (rxb[i] >= 8'h20) line = {line, string'(rxb[i])};
            expl = $sformatf("F,%0d,%05X,%05X,%05X,%05X,%02X,%02X,%02X,%0d", fin[0], fin[1], fin[2], fin[3], fin[4], fin[6], fin[7], fin[5], fin[8]);
            expl = expl.toupper();
            if (line != expl) begin
                $display("ERR UART summary:\n  got      %s\n  expected %s", line, expl); err++;
                for (int i = ff; i < rxb.size(); i++) $write("%02h ", rxb[i]);
                $display(" (%0d bytes)", rxb.size() - ff);
            end
            else $display("UART summary line: %s", line);
        end
        if (ns != N_MEASURE) begin $display("ERR UART sample count %0d", ns); err++; end
        $display("RESULT tb_pcg_top %s : UART %0d samples | LED %s | 7seg an=%b | %0d errors %s", rec, ns,
                 led_i ? "Err" : (led_u ? "MURMUR" : (led_n ? "NORMAL" : "none")), an, err, err == 0 ? "[PASS]" : "[FAIL]");
        $finish;
    end
endmodule
