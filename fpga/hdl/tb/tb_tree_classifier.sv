`timescale 1ns / 1ps
// tb_tree_classifier: feeds the features of all 474 records to the hardware tree and checks its
// decision against MATLAB pcg_tree_predict (sim_data/classifier_vectors.txt).
module tb_tree_classifier;
    logic clk = 0;  always #5 clk = ~clk;
    logic rst = 1, start = 0, rv;
    logic [19:0] EsE, EdE, EsS, pk;  logic [7:0] nS, nMur;
    logic done, alarm, invalid;
    tree_classifier dut (.clk, .rst, .start, .rec_valid(rv), .EsE, .EdE, .EsS, .pkMean(pk),
                         .nS, .nMur, .done, .alarm, .invalid, .low_conf());
    initial begin
        int fd, r, v, e1, e2, e3, p, nm, ns, nd, exp_y, n = 0, err = 0, pos = 0;
        string fn;
        if (!$value$plusargs("VEC=%s", fn)) fn = "../sim_data/classifier_vectors.txt";
        fd = $fopen(fn, "r");
        if (fd == 0) $fatal(1, "missing vector file");
        repeat (3) @(negedge clk);  rst = 0;
        while (!$feof(fd)) begin
            r = $fscanf(fd, "%d %d %d %d %d %d %d %d %d\n", v, e1, e2, e3, p, nm, ns, nd, exp_y);
            if (r != 9) continue;
            rv = v; EsE = e1; EdE = e2; EsS = e3; pk = p; nMur = nm; nS = ns;
            @(negedge clk) start = 1;  @(negedge clk) start = 0;
            wait (done);  @(posedge clk);
            n++;  pos += alarm;
            if (alarm != exp_y) begin
                err++;
                if (err < 10) $display("ERR record %0d: hdl %0d matlab %0d", n, alarm, exp_y);
            end
        end
        $display("RESULT tree_classifier: %0d records, %0d alarms, %0d errors %s", n, pos, err, err == 0 ? "[PASS]" : "[FAIL]");
        $finish;
    end
endmodule
