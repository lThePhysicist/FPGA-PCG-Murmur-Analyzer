function F = pcg_design_filters(P)
%PCG_DESIGN_FILTERS  Two band-pass FIRs (window method) + Q15 integer taps.
%   F.hS, F.hM : floating-point taps (129)
%   F.qS, F.qM : Q15 integer taps (same as the .mem files on the FPGA)

mk = @(band) designfilt('bandpassfir', 'FilterOrder', P.fir_order, ...
    'CutoffFrequency1', band(1), 'CutoffFrequency2', band(2), ...
    'SampleRate', P.fs, 'DesignMethod', 'window');
F.hS = mk(P.band_s).Coefficients(:);
F.hM = mk(P.band_m).Coefficients(:);
F.qS = round(F.hS * 2^P.coef_frac);
F.qM = round(F.hM * 2^P.coef_frac);
lim = 2^15 - 1;
assert(all(abs([F.qS; F.qM]) <= lim), 'Q15 tap does not fit in 16 bits');
end
