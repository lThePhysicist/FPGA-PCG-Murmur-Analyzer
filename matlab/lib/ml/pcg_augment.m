function xa = pcg_augment(x, fs, rs)
%PCG_AUGMENT  Realistic signal-level augmentation (training folds ONLY).
%   rs: RandStream (reproducibility)
%   Applied (all things a real recording can also show):
%     1) time scaling  +-8%  -> heart rate change (resample)
%     2) random start  0-1 s -> different beat phase
%     3) white noise  SNR 18-35 dB -> ambient / contact noise
%     4) gain  0.5-1.5x -> stethoscope pressure / mic gain
%   Gain alone does nothing since the features are ratios; it matters
%   through ADC quantisation and clipping.

x = x(:);
s = 1 + (rand(rs) * 2 - 1) * 0.08;
[p, q] = rat(s, 1e-3);
x = resample(x, q, p);                     % uzunluk ~ 1/s
off = floor(rand(rs) * fs);                % 0..1 s
x = x(1 + min(off, max(0, numel(x) - 5*fs)):end);
snr = 18 + rand(rs) * 17;
pw = mean(x.^2);
x = x + sqrt(pw / 10^(snr/10)) * randn(rs, size(x));
g = 0.5 + rand(rs);
xa = max(min(x * g, 1), -1);
end
