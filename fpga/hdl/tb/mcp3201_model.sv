`timescale 1ns / 1ps
// MCP3201 behavioural model (DS21290F fig. 5-1/5-2):
//   CS falls -> sample; null bit on the 2nd falling edge, B11..B0 on falling edges 3..14
//   (MSB first), then LSB-first B1.. ; DOUT always changes on the falling edge (tDO <= 200 ns).
//   DOUT Hi-Z while CS=1.  Code comes from 'next_code' driven by the parent.
module mcp3201_model (
    input  logic        cs_n,
    input  logic        sck,
    input  logic [11:0] next_code,
    output logic        conv_start,    // 1 pulse per CS falling edge (for counting)
    output tri          dout
);
    logic [11:0] code;
    int          fall;
    logic        d = 1'bz;
    assign dout = d;
    initial conv_start = 0;
    always @(negedge cs_n) begin
        code = next_code;  fall = 0;  d = 1'bz;
        conv_start = 1;  #1 conv_start = 0;
    end
    always @(posedge cs_n) d <= #20 1'bz;
    always @(negedge sck) if (!cs_n) begin
        fall++;
        if (fall == 2)                      d <= #150 1'b0;                 // null bit
        else if (fall >= 3 && fall <= 14)   d <= #150 code[14 - fall];      // B11..B0
        else if (fall >= 15 && fall <= 25)  d <= #150 code[fall - 14];      // LSB-first B1..
        else if (fall > 25)                 d <= #150 1'b0;
    end
endmodule
