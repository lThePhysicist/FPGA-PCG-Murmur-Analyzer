function xq = pcg_adc(x, P)
%PCG_ADC  Quantise the analog signal the same way the board does:
%   analog on uc (pcg_analog_frontend, P.analog_model) -> MCP3201 -> spi_adc_mcp3201.
%   x: audio in [-1, 1] (audioread output). The board's 1.65 V virtual ground
%   maps to ADC code 2048; spi_adc_mcp3201.sv subtracts 2048 -> [-2048, 2047].
x = pcg_analog_frontend(x, P);
half = 2^(P.adc_bits - 1);
xq = min(max(round(x(:) * half), -half), half - 1);
end
