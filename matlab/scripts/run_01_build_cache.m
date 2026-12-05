%% run_01_build_cache.m
% For each of the 474 records:
%   - original signal -> ADC -> pcg_chain (bit-exact) -> features
%   - P.n_aug augmented copies -> same chain -> features
% Output results/feature_cache.mat. Augmented copies keep the source record and patient
% ID, so in CV they are only ever used inside the training fold.
startup_pcg;
P = pcg_config();
D = pcg_load_dataset(P);
F = pcg_design_filters(P);
n = height(D);  K = P.n_aug;
fprintf('Records: %d (positive %d) | patients: %d | augmentation: %d copies/record\n', ...
    n, sum(D.label), numel(unique(D.subject)), K);

Ro = cell(n, 1);  Ra = cell(n, 1);
tic;
parfor i = 1:n
    [x, fs] = audioread(D.wav(i));
    assert(fs == P.fs, 'Fs %d', fs);
    Ro{i} = strip_traces(pcg_chain(pcg_adc(x, P), F, P));
    rs = RandStream('mt19937ar', 'Seed', 1000 + i);
    tmp = cell(1, K);
    for k = 1:K
        tmp{k} = strip_traces(pcg_chain(pcg_adc(pcg_augment(x, P.fs, rs), P), F, P));
    end
    Ra{i} = [tmp{:}];
end
fprintf('Chain time: %.1f s\n', toc);
Ro = [Ro{:}]';  Ra = vertcat(Ra{:});        % Ra: n x K struct

[Xo, NUMo, DENo] = pcg_features(Ro);
Xa = nan(n, K, size(Xo,2));
for k = 1:K, Xa(:, k, :) = pcg_features(Ra(:, k)); end

fprintf('Valid segmentation: %d / %d (positive %d / %d)\n', sum([Ro.valid]), n, ...
    sum([Ro.valid]' & D.label==1), sum(D.label));
fprintf('Bit widths: max|FIR acc| %.3g (%d bit) | max env %.3g (%d bit) | max cumsum %.3g (%d bit)\n', ...
    max([Ro.maxAbsAcc]), ceil(log2(max([Ro.maxAbsAcc])))+1, max([Ro.maxEnv]), ceil(log2(max([Ro.maxEnv]))), ...
    max([Ro.maxCum]), ceil(log2(max([Ro.maxCum]))));
if ~isfolder(P.results_dir), mkdir(P.results_dir); end
save(P.cache_file, 'D', 'Ro', 'Xo', 'NUMo', 'DENo', 'Xa', 'P');

function R = strip_traces(R)
R = rmfield(R, 'events');
end
