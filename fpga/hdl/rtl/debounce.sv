`timescale 1ns / 1ps
// Button sync + debounce + rising-edge pulse
module debounce #(
    parameter int STABLE = 1_000_000      // 10 ms @ 100 MHz
)(
    input  logic clk,
    input  logic btn,
    output logic level,
    output logic pulse
);
    logic [2:0] s = '0;
    logic [$clog2(STABLE+1)-1:0] cnt = '0;
    logic lvl = 1'b0, lvl_q = 1'b0;
    always_ff @(posedge clk) begin
        s <= {s[1:0], btn};
        if (s[2] == lvl) cnt <= '0;
        else if (cnt == STABLE) begin lvl <= s[2]; cnt <= '0; end
        else cnt <= cnt + 1'b1;
        lvl_q <= lvl;
    end
    assign level = lvl;
    assign pulse = lvl & ~lvl_q;
endmodule
