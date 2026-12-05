`timescale 1ns / 1ps
// 8N1 UART transmitter. Basys3 USB-UART (FT2232) -> PC.  DIV = CLK/baud (115200 -> 868)
module uart_tx #(
    parameter int DIV = 868
)(
    input  logic       clk,
    input  logic       rst,
    input  logic       start,
    input  logic [7:0] data,
    output logic       tx,
    output logic       busy
);
    logic [$clog2(DIV)-1:0] cnt;
    logic [3:0]             bitn;
    logic [9:0]             sh;
    always_ff @(posedge clk) begin
        if (rst) begin
            tx <= 1'b1; busy <= 1'b0; cnt <= '0; bitn <= '0; sh <= '1;
        end else if (!busy) begin
            tx <= 1'b1;
            if (start) begin
                sh <= {1'b1, data, 1'b0};   // stop, data (LSB first), start
                busy <= 1'b1; cnt <= '0; bitn <= '0;
            end
        end else begin
            tx <= sh[0];
            if (cnt == DIV-1) begin
                cnt <= '0;
                sh  <= {1'b1, sh[9:1]};
                if (bitn == 4'd9) busy <= 1'b0;
                bitn <= bitn + 1'b1;
            end else cnt <= cnt + 1'b1;
        end
    end
endmodule
