function Q = pcg_capture_check(C, P)
%PCG_CAPTURE_CHECK  Quality of a board capture and a gain suggestion.
%   Q = pcg_capture_check(C, P)   C: output of pcg_uart_capture (or C from a .mat)
%   Checks:
%     * DC offset   : code should be ~2048 in silence (check V_MID and IN- = GND)
%     * clipping    : fraction of samples stuck at 0 or 4095 (gain too high)
%     * level       : peak of the S1/S2 band envelope (gain too low?)
%     * segmentation: same chain as the board; valid?, how many systoles/diastoles
%   Suggests an R5 value (100k / 220k / 470k) and whether to repeat the measurement.
code = C.code(:);
Q.n          = numel(code);
Q.dc_code    = mean(code);
Q.clip_frac  = mean(code <= 2 | code >= 4093);
Q.p2p_lsb    = prctile(code, 99.5) - prctile(code, 0.5);
Q.rms_lsb    = std(code);
F = pcg_design_filters(P);
R = pcg_chain(code - 2048, F, P);
Q.valid = R.valid;  Q.nS = R.nS;  Q.nD = R.nD;
Q.R_sd  = R.EsE / max(1, R.EdE);
Q.bpm   = 60 * R.nPk / 2 / (Q.n / P.fs - P.skip / P.fs);

msg = strings(0);
if abs(Q.dc_code - 2048) > 150
    msg(end+1) = sprintf('DC offset %.0f (expected 2048): check V_MID (1.65 V), R7 and U2 pin 3 (IN- = GND).', Q.dc_code);
end
if Q.clip_frac > 0.002
    msg(end+1) = sprintf('Clipping %%%.2f: gain too high. If R5 = 220k, use 100k (x23 -> x11).', 100*Q.clip_frac);
elseif Q.p2p_lsb < 200
    msg(end+1) = sprintf('Signal small (%d LSB p-p): if R5 = 220k, use 470k (x23 -> x48) or press the stethoscope harder.', round(Q.p2p_lsb));
end
if ~Q.valid
    msg(end+1) = sprintf('Poor segmentation (systole %d, diastole %d): measure again without moving the stethoscope.', Q.nS, Q.nD);
end
if isempty(msg), msg = "Capture OK: offset, level and segmentation fine."; end
Q.advice = msg;
fprintf('Offset %.0f | p-p %d LSB | clip %%%.2f | valid %d (S %d, D %d) | R_sd %.2f | ~%.0f bpm\n', ...
    Q.dc_code, round(Q.p2p_lsb), 100*Q.clip_frac, Q.valid, Q.nS, Q.nD, Q.R_sd, Q.bpm);
fprintf('  - %s\n', msg);
end
