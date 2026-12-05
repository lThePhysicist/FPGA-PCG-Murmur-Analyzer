`timescale 1ns / 1ps
// tb_pcg_core: BIT-EXACT comparison of pcg_core + tree_classifier against the MATLAB golden vectors.
//   +REC=<sim_data/record dir>   e.g. +REC=../../sim_data/b0008
// Compared: every FIR output (2x16000), every envelope sample (2x16000),
// every event (index, type, a, b), every window mean, final features and decision.
module tb_pcg_core;
    import pcg_params_pkg::*;
    logic clk = 0;  always #5 clk = ~clk;
    logic clr = 1, sv = 0;
    logic signed [15:0] sample;

    logic signed [19:0] fir_s, fir_m;  logic fir_valid;
    logic [19:0] env_s, env_m;         logic env_valid;
    logic ev_valid; logic [15:0] ev_idx, ev_a, ev_b; logic [1:0] ev_typ;
    logic res_valid; logic [1:0] res_typ; logic [19:0] res_mM, res_mS;
    logic [19:0] EsE, EdE, EsS, pkMean;  logic [7:0] nS, nD, nMur;  logic [15:0] nPk;
    logic [9:0] bpm;  logic bpm_valid;  int gbpm[0:2];
    logic rec_valid, busy, cls_start = 0, cls_done, alarm, invalid;

    pcg_core dut (.clk, .clr, .sample_valid(sv), .sample, .fir_s, .fir_m, .fir_valid,
        .env_s, .env_m, .env_valid, .ev_valid, .ev_idx, .ev_typ, .ev_a, .ev_b,
        .res_valid, .res_typ, .res_mM, .res_mS, .EsE, .EdE, .EsS, .pkMean,
        .nS, .nD, .nMur, .nPk, .bpm, .bpm_valid, .rec_valid, .busy);
    tree_classifier cls (.clk, .rst(clr), .start(cls_start), .rec_valid, .EsE, .EdE, .EsS,
        .pkMean, .nS, .nMur, .done(cls_done), .alarm, .invalid, .low_conf());

    string rec;
    int N;
    logic [15:0] x   [0:N_MEASURE-1];
    int gFs [0:N_MEASURE-1], gFm [0:N_MEASURE-1], gEs [0:N_MEASURE-1], gEm [0:N_MEASURE-1];
    int gev [0:63][0:5];  int nev = 0;
    int fin [0:8];
    int iF = 0, iE = 0, iEv = 0, iRes = 0, err = 0, chk = 0;

    task automatic read_int(input string fn, output int a [0:N_MEASURE-1]);
        int fd, v, k; fd = $fopen(fn, "r"); k = 0;
        if (fd == 0) $fatal(1, "missing file: %s", fn);
        while (!$feof(fd) && k < N_MEASURE) if ($fscanf(fd, "%d\n", v) == 1) begin a[k] = v; k++; end
        $fclose(fd);
    endtask

    // ---- comparisons ----
    always @(posedge clk) begin
        if (fir_valid) begin
            chk += 2;
            if (fir_s !== gFs[iF] || fir_m !== gFm[iF]) begin
                if (err < 10) $display("ERR FIR n=%0d  hdl %0d/%0d  matlab %0d/%0d", iF+1, fir_s, fir_m, gFs[iF], gFm[iF]);
                err++;
            end
            iF++;
        end
        if (env_valid) begin
            chk += 2;
            if (env_s !== gEs[iE] || env_m !== gEm[iE]) begin
                if (err < 10) $display("ERR ENV n=%0d  hdl %0d/%0d  matlab %0d/%0d", iE+1, env_s, env_m, gEs[iE], gEm[iE]);
                err++;
            end
            iE++;
        end
        if (ev_valid) begin
            chk++;
            if (iEv >= nev || ev_idx != gev[iEv][0] || ev_typ != gev[iEv][1] ||
                (ev_typ != 0 && (ev_a != gev[iEv][2] || ev_b != gev[iEv][3]))) begin
                $display("ERR EVENT %0d  hdl idx=%0d typ=%0d a=%0d b=%0d", iEv, ev_idx, ev_typ, ev_a, ev_b);
                err++;
            end
            iEv++;
        end
        if (res_valid) begin
            while (iRes < nev && gev[iRes][1] == 0) iRes++;
            chk++;
            if (res_mM != gev[iRes][4] || res_mS != gev[iRes][5]) begin
                $display("ERR WINDOW %0d  hdl mM=%0d mS=%0d  matlab %0d %0d", iRes, res_mM, res_mS, gev[iRes][4], gev[iRes][5]);
                err++;
            end
            iRes++;
        end
    end

    initial begin
        int fd, r, a0, a1, a2, a3, a4, a5;
        if (!$value$plusargs("REC=%s", rec)) rec = "../sim_data/b0008";
        $readmemh({rec, "/input.hex"}, x);
        read_int({rec, "/fir_s.txt"}, gFs);  read_int({rec, "/fir_m.txt"}, gFm);
        read_int({rec, "/env_s.txt"}, gEs);  read_int({rec, "/env_m.txt"}, gEm);
        fd = $fopen({rec, "/events.txt"}, "r");
        while (!$feof(fd)) begin
            r = $fscanf(fd, "%d %d %d %d %d %d\n", a0, a1, a2, a3, a4, a5);
            if (r == 6) begin gev[nev][0]=a0; gev[nev][1]=a1; gev[nev][2]=a2; gev[nev][3]=a3; gev[nev][4]=a4; gev[nev][5]=a5; nev++; end
        end
        $fclose(fd);
        fd = $fopen({rec, "/final.txt"}, "r");
        r = $fscanf(fd, "%d %d %d %d %d %d %d %d %d", fin[0], fin[1], fin[2], fin[3], fin[4], fin[5], fin[6], fin[7], fin[8]);
        $fclose(fd);
        fd = $fopen({rec, "/bpm.txt"}, "r");
        r = $fscanf(fd, "%d %d %d", gbpm[0], gbpm[1], gbpm[2]);
        $fclose(fd);

        repeat (5) @(negedge clk);  clr = 0;
        for (int n = 0; n < N_MEASURE; n++) begin
            @(negedge clk);  sample = x[n];  sv = 1;
            @(negedge clk);  sv = 0;
            repeat (200) @(posedge clk);          // FIR 131 cycles + event processing
        end
        repeat (500) @(posedge clk);
        @(negedge clk) cls_start = 1;  @(negedge clk) cls_start = 0;
        wait (cls_done);  @(posedge clk);

        chk += 9;
        if (rec_valid != fin[0] || EsE != fin[1] || EdE != fin[2] || EsS != fin[3] || pkMean != fin[4] ||
            nMur != fin[5] || nS != fin[6] || nD != fin[7] || alarm != fin[8]) begin
            $display("ERR FINAL  hdl v=%0d EsE=%0d EdE=%0d EsS=%0d pk=%0d nMur=%0d nS=%0d nD=%0d alarm=%0d",
                     rec_valid, EsE, EdE, EsS, pkMean, nMur, nS, nD, alarm);
            $display("       matlab %0d %0d %0d %0d %0d %0d %0d %0d %0d", fin[0], fin[1], fin[2], fin[3], fin[4], fin[5], fin[6], fin[7], fin[8]);
            err++;
        end
        chk++;
        if (bpm != gbpm[0]) begin $display("ERR BPM hdl %0d matlab %0d", bpm, gbpm[0]); err++; end
        if (iF != N_MEASURE || iE != N_MEASURE || iEv != nev) begin
            $display("ERR COUNT  FIR %0d env %0d event %0d/%0d", iF, iE, iEv, nev); err++;
        end
        $display("RESULT %s : %0d compares, %0d errors | events %0d | v=%0d EsE=%0d EdE=%0d pk=%0d BPM=%0d -> %s%s",
                 rec, chk, err, nev, rec_valid, EsE, EdE, pkMean, bpm,
                 invalid ? "Err" : (alarm ? "MURMUR" : "NORMAL"), err == 0 ? "  [PASS]" : "  [FAIL]");
        $finish;
    end
endmodule
