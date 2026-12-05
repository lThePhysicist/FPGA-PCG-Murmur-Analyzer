%% run_07_bpm_validation.m
% Compare the hardware BPM (bpm_calc.sv = pcg_chain R.bpm) with the dataset's beat-count label.
% Label: training_b_murmur_labels.csv 'n_beats' (Springer automatic segmentation, whole record).
% Reference BPM = 60 * n_beats / record length.
startup_pcg;
P = pcg_config();
L = load(P.cache_file);
T = readtable(P.label_csv, 'TextType', 'string');
[tf, loc] = ismember(L.D.rec, T.rec);
nb = T.n_beats(loc);
v = [L.Ro.valid]' & nb > 0;
dur = arrayfun(@(i) numel(audioread(L.D.wav(i))) / P.fs, (1:height(L.D))');
ref = 60 * nb ./ dur;
est = [L.Ro.bpm]';
e = est(v) - ref(v);
fprintf('Valid %d records | reference BPM median %.1f | measured median %.1f\n', sum(v), median(ref(v)), median(est(v)));
fprintf('Mean abs error %.1f BPM | median abs error %.1f BPM | within 10%%: %%%.1f | r = %.3f\n', ...
    mean(abs(e)), median(abs(e)), 100*mean(abs(e) ./ ref(v) <= 0.10), corr(est(v), ref(v)));
fd = fullfile(P.results_dir, 'figures');
f = figure('Visible', 'off', 'Color', 'w', 'Theme', 'light', 'Position', [0 0 620 520]);
scatter(ref(v), est(v), 14, 'filled', 'MarkerFaceAlpha', 0.5); hold on; grid on;
lim = [30 160]; plot(lim, lim, 'k--'); plot(lim, 1.1*lim, 'k:'); plot(lim, 0.9*lim, 'k:'); xlim(lim); ylim(lim);
xlabel('Reference BPM (dataset beat label)'); ylabel('Hardware BPM (bpm\_calc)');
title(sprintf('Heart rate: MAE %.1f BPM, r = %.2f (%d records)', mean(abs(e)), corr(est(v), ref(v)), sum(v)));
exportgraphics(f, fullfile(fd, '06_bpm.png'), 'Resolution', 150);
save(fullfile(P.results_dir, 'bpm_validation.mat'), 'ref', 'est', 'v');
