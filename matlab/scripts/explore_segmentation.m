%% explore_segmentation.m
% Peak tracking / segmentation parameter sweep. Problem: refractory M = 0.3 s
% was picked for adults (training-b, ~60-80 bpm); in CirCor (children, median
% ~103 bpm) S1->S2 is 0.2-0.25 s so S2 gets missed and systole and
% diastole get mixed up (BPM accuracy ~0% above 90 bpm).
% Metrics:
%   * CirCor: is the BPM estimate within 20% of the rate from the expert S1 labels (tsv)
%   * CirCor and training-b: single-feature AUC of R_sd, R_sp (valid windows)
% Adaptive refractory (P.Madapt): M_eff = max(Mmin, Madapt/8 of the mean interval)
startup_pcg;
P0 = pcg_config();
root = fullfile(P0.data_dir, 'circor');
L = load(fullfile(P0.results_dir, 'circor_cache.mat'));  C = L.C;
Lb = load(P0.cache_file);  Db = Lb.D;
F = pcg_design_filters(P0);
W = P0.n_measure;  skip = P0.ignore_s * P0.fs;

% --- CirCor windows (ADC codes) + true heart rate: prepared once ---
[ur, ~, ri] = unique(C.rec);
xw = cell(numel(C.rec), 1);  hrU = nan(numel(ur), 1);
for i = 1:numel(ur)
    [x, fs] = audioread(ur(i));
    x = resample(x(:,1), P0.fs, fs);  x = x / max(1e-9, max(abs(x))) * 0.9;
    xq = pcg_adc(x, P0);
    s0 = min(skip, max(0, numel(xq) - W));
    ii = find(ri == i);
    for k = 1:numel(ii)
        a = s0 + (C.win(ii(k)) - 1) * W + 1;  xw{ii(k)} = xq(a:a+W-1);
    end
    M = readmatrix(replace(ur(i), ".wav", ".tsv"), 'FileType', 'text');
    s1 = M(M(:,3) == 1, 1);
    if numel(s1) > 2, hrU(i) = 60 / median(diff(s1)); end
end
hr = hrU(ri);  yc = C.label;
% --- training-b original records ---
xb = cell(height(Db), 1);
for i = 1:height(Db)
    [x, ~] = audioread(fullfile(P0.wav_dir, Db.rec(i) + ".wav"));   % cache holds an old Windows path
    xb{i} = pcg_adc(x, P0);
end
yb = Db.label;

cfg = struct('name', {}, 'M', {}, 'sysMin', {}, 'split0', {}, 'Madapt', {});
add = @(nm, M, sm, sp, ad) struct('name', nm, 'M', M, 'sysMin', sm, 'split0', sp, 'Madapt', ad);
cfg(end+1) = add('mevcut (M 0,30 s)',         600, 240, 840, 0);
cfg(end+1) = add('M 0,25 s',                  500, 220, 770, 0);
cfg(end+1) = add('M 0,22 s',                  440, 200, 720, 0);
cfg(end+1) = add('M 0,20 s',                  400, 200, 700, 0);
cfg(end+1) = add('M 0,18 s',                  360, 180, 680, 0);
cfg(end+1) = add('M 0,20 s, sysMin 0,15',     400, 300, 700, 0);
cfg(end+1) = add('M 0,15 s',                  300, 160, 600, 0);

res = [];
for c = 1:numel(cfg)
    P = P0;  P.M = cfg(c).M;  P.sysMin = cfg(c).sysMin;  P.split0 = cfg(c).split0;  P.Madapt = cfg(c).Madapt;
    Rc = cell(numel(xw), 1);  Rb = cell(numel(xb), 1);
    parfor i = 1:numel(xw), Rc{i} = rmfield(pcg_chain(xw{i}, F, P), 'events'); end
    parfor i = 1:numel(xb), Rb{i} = rmfield(pcg_chain(xb{i}, F, P), 'events'); end
    Rc = [Rc{:}]';  Rb = [Rb{:}]';
    Xc = pcg_features(Rc);  Xb = pcg_features(Rb);
    bpm = [Rc.bpm]';  ok = ~isnan(hr) & bpm > 0;
    hrOK = mean(abs(bpm(ok) - hr(ok)) < 0.2 * hr(ok));
    hrOKfast = mean(abs(bpm(ok & hr >= 100) - hr(ok & hr >= 100)) < 0.2 * hr(ok & hr >= 100));
    auc = @(y, x) aucv(y, x);
    r = [hrOK, hrOKfast, mean([Rc.valid]), auc(yc, Xc(:,1)), auc(yc, Xc(:,2)), mean([Rb.valid]), auc(yb, Xb(:,1)), auc(yb, Xb(:,2))];
    res = [res; r]; %#ok<AGROW>
    fprintf('%-26s | CirCor BPM ok %4.1f%% (HR>=100: %4.1f%%) valid %4.1f%% AUC R_sd %.3f R_sp %.3f | b: valid %4.1f%% AUC R_sd %.3f R_sp %.3f\n', ...
        cfg(c).name, 100*r(1), 100*r(2), 100*r(3), r(4), r(5), 100*r(6), r(7), r(8));
end
save(fullfile(P0.results_dir, 'segmentation_sweep.mat'), 'cfg', 'res');

function a = aucv(y, x)
    m = ~isnan(x);
    [~, ~, ~, a] = perfcurve(y(m), x(m), 1);
end
