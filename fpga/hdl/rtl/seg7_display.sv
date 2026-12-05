`timescale 1ns / 1ps
// 4-digit 7-segment (Basys3, active low). Modes:
//   0 "PCG "   idle           1 " -- "  IGNORE (place the stethoscope)
//   2 countdown  seconds left   3 "UFUr" murmur   4 "nor " normal   5 "Err " not enough beats
//   6 "b072"   heart rate (BPM)
module seg7_display #(
    parameter int REFRESH_BITS = 17      // 100 MHz / 2^17 ~ 763 Hz digit scan
)(
    input  logic       clk,
    input  logic [2:0] mode,
    input  logic [7:0] seconds,
    input  logic [9:0] bpm,
    output logic [6:0] seg,              // {g,f,e,d,c,b,a}
    output logic [3:0] an
);
    localparam logic [6:0] C_BL = 7'b1111111, C_DASH = 7'b0111111,
        C_P = 7'b0001100, C_C = 7'b1000110, C_G = 7'b1000010, C_U = 7'b1000001,
        C_F = 7'b0001110, C_u = 7'b1100011, C_r = 7'b0101111, C_n = 7'b0101011,
        C_o = 7'b0100011, C_E = 7'b0000110, C_b = 7'b0000011;

    function automatic logic [6:0] dig(input logic [3:0] d);
        case (d)
            0: dig = 7'b1000000; 1: dig = 7'b1111001; 2: dig = 7'b0100100; 3: dig = 7'b0110000;
            4: dig = 7'b0011001; 5: dig = 7'b0010010; 6: dig = 7'b0000010; 7: dig = 7'b1111000;
            8: dig = 7'b0000000; 9: dig = 7'b0010000; default: dig = C_BL;
        endcase
    endfunction

    logic [REFRESH_BITS-1:0] rc = '0;
    always_ff @(posedge clk) rc <= rc + 1'b1;
    wire [1:0] pos = rc[REFRESH_BITS-1 -: 2];

    logic [6:0] ch [0:3];                // ch[3] is the leftmost digit
    always_comb begin
        ch[3] = C_BL; ch[2] = C_BL; ch[1] = C_BL; ch[0] = C_BL;
        case (mode)
            3'd0: begin ch[3] = C_P; ch[2] = C_C; ch[1] = C_G; end
            3'd1: begin ch[2] = C_DASH; ch[1] = C_DASH; end
            3'd2: begin ch[1] = dig(4'(seconds / 10)); ch[0] = dig(4'(seconds % 10)); end
            3'd3: begin ch[3] = C_U; ch[2] = C_F; ch[1] = C_u; ch[0] = C_r; end
            3'd4: begin ch[3] = C_n; ch[2] = C_o; ch[1] = C_r; end
            3'd5: begin ch[3] = C_E; ch[2] = C_r; ch[1] = C_r; end
            3'd6: begin ch[3] = C_b; ch[2] = dig(4'(bpm / 100)); ch[1] = dig(4'((bpm / 10) % 10)); ch[0] = dig(4'(bpm % 10)); end
            default: ;
        endcase
    end

    always_comb begin
        an  = ~(4'b0001 << pos);
        seg = ch[pos];
    end
endmodule
