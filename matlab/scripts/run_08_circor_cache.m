%% run_08_circor_cache.m
% CirCor DigiScope (PhysioNet 2022, v1.0.3, training part: 942 patients, 3163 recordings)
% passed through the SAME chain as the board, building a feature cache.
%   4 kHz -> 2 kHz (resample) -> board analog model -> MCP3201 -> pcg_chain (bit-exact)
% The board does 2 s IGNORE + 8 s MEASURE; long recordings give up to
% P.circor_max_win consecutive 8 s windows (first 2 s skipped). All windows of a
% patient stay in the same CV fold (subject = Patient ID).
%
% Label (per recording location):
%   1 : patient "Present", this location in "Murmur locations", systolic murmur
%   0 : patient "Absent"
%   excluded: "Unknown", diastolic only, locations where a murmur patient's murmur isn't heard
% Grade: Systolic murmur grading I/VI = weak, II/VI and III/VI = strong.
% Data: data/circor/training_data.csv + training_data/*.wav (not in the repo)
startup_pcg;
P = pcg_config();
root = fullfile(P.data_dir, 'circor');
opts = detectImportOptions(fullfile(root, 'training_data.csv'), 'VariableNamingRule', 'preserve');
opts = setvartype(opts, opts.VariableNames, 'string');      % keep "nan" as text
T = readtable(fullfile(root, 'training_data.csv'), opts);
F = pcg_design_filters(P);
maxWin = 3;  W = P.n_measure;  skip = P.ignore_s * P.fs;

rec = strings(0,1); subj = strings(0,1); lab = []; grade = strings(0,1); loc = strings(0,1); win = [];
for i = 1:height(T)
    m = T.("Murmur")(i);
    if m == "Unknown", continue; end
    locs = split(T.("Recording locations:")(i), "+");
    mlocs = split(T.("Murmur locations")(i), "+");
    sysT = T.("Systolic murmur timing")(i);
    for k = 1:numel(locs)
        if m == "Present"
            if ismissing(sysT) || sysT == "nan" || ~any(mlocs == locs(k)), continue; end
            y = 1;
        else
            y = 0;
        end
        base = T.("Patient ID")(i) + "_" + locs(k);
        f = fullfile(root, 'training_data', base + ".wav");
        if ~isfile(f), continue; end
        rec(end+1,1) = f; subj(end+1,1) = string(T.("Patient ID")(i)); lab(end+1,1) = y; %#ok<AGROW>
        grade(end+1,1) = T.("Systolic murmur grading")(i); loc(end+1,1) = locs(k); %#ok<AGROW>
    end
end
fprintf('CirCor recordings: %d (murmur %d, patients %d)\n', numel(rec), sum(lab), numel(unique(subj)));

n = numel(rec);  R = cell(n, 1);
tic;
parfor i = 1:n
    [x, fs] = audioread(rec(i));
    x = resample(x(:,1), P.fs, fs);                 % 4 kHz -> 2 kHz (includes the low-pass)
    x = x / max(1e-9, max(abs(x))) * 0.9;           % near full scale, like setting the gain on the board
    xq = pcg_adc(x, P);
    out = [];
    s0 = min(skip, max(0, numel(xq) - W));          % shorten IGNORE on short recordings
    for w = 0:maxWin-1
        a = s0 + w*W + 1;  b = a + W - 1;
        if b > numel(xq), break; end
        r = pcg_chain(xq(a:b), F, P);
        r = rmfield(r, 'events');  r.win = w + 1;
        out = [out, r]; %#ok<AGROW>
    end
    R{i} = out;
end
fprintf('Chain time: %.1f s\n', toc);

% expand windows into rows
Rw = [];  idx = [];
for i = 1:n
    Rw = [Rw, R{i}]; idx = [idx; repmat(i, numel(R{i}), 1)]; %#ok<AGROW>
end
[Xo, NUM, DEN] = pcg_features(Rw(:));
C.rec = rec(idx); C.subject = subj(idx); C.label = lab(idx); C.grade = grade(idx);
C.loc = loc(idx); C.win = [Rw.win]'; C.valid = [Rw.valid]';
C.Xo = Xo; C.NUM = NUM; C.DEN = DEN; C.R = Rw(:);
fprintf('Windows: %d (murmur %d) | valid segmentation %.1f%%\n', numel(idx), sum(C.label), 100*mean(C.valid));
save(fullfile(P.results_dir, 'circor_cache.mat'), 'C', '-v7');
