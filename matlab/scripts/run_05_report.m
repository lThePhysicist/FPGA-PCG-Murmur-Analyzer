%% run_05_report.m  - result figures and summary (results/figures, results/RESULTS.txt)
startup_pcg;
P = pcg_config();
L = load(P.cache_file);  M = load(fullfile(P.results_dir, 'final_model.mat'));
D = L.D;  y = D.label;  v = [L.Ro.valid]';  F = pcg_design_filters(P);
fd = fullfile(P.results_dir, 'figures');  if ~isfolder(fd), mkdir(fd); end
fig = @(w, h) figure('Visible', 'off', 'Color', 'w', 'Theme', 'light', 'Position', [0 0 w h]);
res = M.res;

%% 1) filters
f1 = fig(1000, 420);
[H1, f] = freqz(F.hS, 1, 4096, P.fs);  H2 = freqz(F.hM, 1, 4096, P.fs);
H1q = freqz(F.qS / 2^15, 1, 4096, P.fs);  H2q = freqz(F.qM / 2^15, 1, 4096, P.fs);
plot(f, 20*log10(abs(H1)), 'LineWidth', 2); hold on; plot(f, 20*log10(abs(H2)), 'LineWidth', 2);
plot(f, 20*log10(abs(H1q)), 'k:', f, 20*log10(abs(H2q)), 'k:');
xlim([0 1000]); ylim([-90 5]); grid on; xlabel('Frequency (Hz)'); ylabel('Gain (dB)');
legend('S1/S2 20–100 Hz', 'Murmur 100–400 Hz', 'Q15 (FPGA)', 'Location', 'southwest');
title('129-tap FIR filters (float and FPGA Q15 almost overlap)');
exportgraphics(f1, fullfile(fd, '01_filters.png'), 'Resolution', 150);

%% 2) example records: detected systole/diastole windows
f2 = fig(1400, 700);
ex = [find(v & y==1 & M.predAll(:,1)==1, 1); find(v & y==0 & M.predAll(:,1)==0, 1)];
for c = 1:2
    i = ex(c);  [x, ~] = audioread(D.wav(i));
    R = pcg_chain(pcg_adc(x, P), F, P, true);  t = (1:numel(R.eS))' / P.fs;
    subplot(2, 2, c);  hold on;
    yl = [0 max(R.eS) * 1.05];
    for k = 1:size(R.events, 1)
        e = R.events(k, :);
        if e(2) == 0, continue; end
        col = [1 .85 .85];  if e(2) == 2, col = [.85 .9 1]; end
        patch([e(3) e(4) e(4) e(3)] / P.fs, [yl(1) yl(1) yl(2) yl(2)], col, 'EdgeColor', 'none');
    end
    plot(t, R.eS, 'k');  plot(R.events(:,1) / P.fs, R.eS(R.events(:,1)), 'rv', 'MarkerFaceColor', 'r');
    ylim(yl); xlim([0 P.measure_s]);
    title(sprintf('%s (%s) – S1/S2 envelope, red = systole, blue = diastole', D.rec(i), D.group(i)), 'Interpreter', 'none');
    subplot(2, 2, 2 + c);  plot(t, R.eM, 'Color', [.85 .33 .1]); xlim([0 P.measure_s]); grid on;
    title(sprintf('Murmur band envelope | R_{sd} = %.2f, R_{sp} = %.3f', R.EsE / R.EdE, R.EsE / R.pkMean));
    xlabel('Time (s)');
end
exportgraphics(f2, fullfile(fd, '02_segmentation.png'), 'Resolution', 130);

%% 3) method comparison
f3 = fig(1000, 460);
names = {'Decision tree + augmentation', 'Decision tree (no augmentation)', 'Two-threshold rule', 'OLD: record-wise split (leaky)'};
S = [res.tree, res.tree_noaug, res.rule, res.leaky_record_split];
V = [[S.sens]; [S.spec]; [S.bacc]]' * 100;
E = cell2mat(arrayfun(@(s) s.sd(1:3), S, 'UniformOutput', false)') * 100;
b = bar(V); hold on; grid on;
for k = 1:3, errorbar(b(k).XEndPoints, V(:,k), E(:,k), 'k.', 'LineWidth', 1); end
set(gca, 'XTickLabel', names); ylabel('%'); ylim([0 100]);
legend('Sensitivity', 'Specificity', 'Balanced accuracy', 'Location', 'northoutside', 'Orientation', 'horizontal');
title('Patient-wise nested CV (10 repeats × 5 folds) – error bars: std across repeats');
exportgraphics(f3, fullfile(fd, '03_methods.png'), 'Resolution', 150);

%% 4) feature space and decision boundary
f4 = fig(800, 620);
X = L.Xo;
gscatter(X(v,1), X(v,2), categorical(y(v), [0 1], {'no murmur', 'systolic murmur'}), [0.2 0.4 0.8; 0.85 0.2 0.2], 'o.', [5 14]);
hold on; set(gca, 'XScale', 'log', 'YScale', 'log'); grid on;
T = M.T;  if T.node(1).feat == 1, xline(T.node(1).K / 2^P.thr_frac, 'k--', 'LineWidth', 1.5); end
xlabel('R_{sd} = EsE / EdE'); ylabel('R_{sp} = EsE / pkMean');
title(sprintf('Final model: %d nodes (R_{sd} threshold %.3f)', numel(T.node), T.node(1).K / 2^P.thr_frac));
exportgraphics(f4, fullfile(fd, '04_feature_space.png'), 'Resolution', 150);

%% 5) confusion matrix (CV, majority vote over 10 repeats)
f5 = fig(560, 480);
p = mean(M.predAll, 2) > 0.5;
confusionchart(categorical(y, [0 1], {'no murmur', 'murmur'}), categorical(double(p), [0 1], {'no murmur', 'murmur'}), ...
    'Title', 'Patient-wise CV – 474 records', 'RowSummary', 'row-normalized');
exportgraphics(f5, fullfile(fd, '05_confusion.png'), 'Resolution', 150);

%% 6) summary text
fid = fopen(fullfile(P.results_dir, 'RESULTS.txt'), 'w');
fprintf(fid, 'PCG murmur detection - results (%s)\n', char(datetime('now')));
fprintf(fid, 'Data: PhysioNet/CinC 2016 training-b, %d records, %d patients, %d systolic murmurs\n', numel(y), numel(unique(D.subject)), sum(y));
fprintf(fid, 'Valid segmentation: %d/%d (murmur %d/%d)\n\n', sum(v), numel(v), sum(v & y==1), sum(y));
lbl = {'tree', 'tree_noaug', 'rule', 'leaky_record_split'};
for k = 1:4
    s = res.(lbl{k});
    fprintf(fid, '%-22s sens %5.1f%%  spec %5.1f%%  bacc %5.1f%%  acc %5.1f%%\n', lbl{k}, 100*s.sens, 100*s.spec, 100*s.bacc, 100*s.acc);
end
fprintf(fid, '\nFinal tree (%d nodes):\n', numel(M.T.node));
for i = 1:numel(M.T.node)
    nd = M.T.node(i);
    if nd.feat, fprintf(fid, '  node %d: %s < %.4f ? -> %d : -> %d\n', i, M.T.names{nd.feat}, nd.K/2^16, nd.left, nd.right);
    else,       fprintf(fid, '  node %d: leaf class %d\n', i, nd.cls); end
end
fclose(fid);
type(fullfile(P.results_dir, 'RESULTS.txt'));
