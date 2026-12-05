function y = pcg_analog_frontend(x, P)
%PCG_ANALOG_FRONTEND  Discrete model of the PCG mic board rev 2 frequency response.
%   Makes dataset recordings look like what my board feeds the ADC,
%   so the trained model sees the same filtering as the hardware.
%     * C3-R7 and C5-R4 high-pass corners  ~1.6 Hz (two 1st-order)
%     * U1B unity-gain Sallen-Key low-pass: R8=R9=8.2k, C7=47n, C8=22n
%       (fc ~603 Hz, Q ~0.73)
%     * R6-C6 RC low-pass (1.59 kHz)
%   Gain (x23) is not modelled: the features are ratios so it cancels; ADC
%   level is varied separately by the gain augmentation in pcg_augment.
%   Analog -> discrete: prewarped bilinear, Fs = P.fs.
if ~isfield(P, 'analog_model') || ~P.analog_model, y = x; return; end
persistent cache
key = P.fs;
if isempty(cache) || cache.fs ~= key
    R = 8.2e3; C7 = 47e-9; C8 = 22e-9;      % JLCPCB basic parts (KiCad board)
    w0 = 1 / (R * sqrt(C7 * C8));  Q = sqrt(C7 * C8) / (2 * C8);
    [bS, aS] = bilinear(w0^2, [1 w0/Q w0^2], P.fs, w0 / (2*pi));          % Sallen-Key
    wr = 1 / (1e3 * 100e-9);
    [bR, aR] = bilinear(wr, [1 wr], P.fs, min(wr/(2*pi), 0.45*P.fs));     % RC
    wh = 1 / (1e-6 * 100e3);
    [bH, aH] = bilinear([1 0], [1 wh], P.fs, wh / (2*pi));               % 1.6 Hz HPF
    b = conv(conv(conv(bS, bR), bH), bH);  a = conv(conv(conv(aS, aR), aH), aH);
    cache = struct('fs', key, 'b', b, 'a', a);
end
y = filter(cache.b, cache.a, x(:));
end
