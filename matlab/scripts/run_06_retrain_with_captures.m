%% run_06_retrain_with_captures.m
% Add the recordings captured with my own board (results/captures) to the dataset,
% re-evaluate and retrain. Board captures have already passed the analog front-end,
% so pcg_analog_frontend is NOT applied; the ADC codes go straight into the chain.
%
% results/captures/labels.csv format (UTF-8, with header):
%   file,label,person
%   p01_m1,1,p01                    (1 = systolic murmur, 0 = none; doctor's label)
%
% Still evaluated PATIENT-wise: all measurements of one person in the same fold.
% Then: run_03_export_hardware -> Vivado scripts/run_sim.sh -> build_bitstream.tcl
startup_pcg;
P = pcg_config();
assert(isfile(P.capture_csv), 'Label file not found: %s', P.capture_csv);
L = load(P.cache_file);
E = readtable(P.capture_csv, 'TextType', 'string');
F = pcg_design_filters(P);
n = height(E);  Rc = cell(n, 1);  Rca = cell(n, 1);
for i = 1:n
    S = load(fullfile(P.capture_dir, E.file(i) + ".mat"), 'C');
    xq = S.C.xq(:);
    Rc{i} = rmfield(pcg_chain(xq, F, P), 'events');
    rs = RandStream('mt19937ar', 'Seed', 5000 + i);  tmp = cell(1, P.n_aug);
    for k = 1:P.n_aug                     % augmentation on board captures: no analog model
        Pk = P;  Pk.analog_model = false;
        tmp{k} = rmfield(pcg_chain(pcg_adc(pcg_augment(xq / 2048, P.fs, rs), Pk), F, P), 'events');
    end
    Rca{i} = [tmp{:}];
end
Rc = [Rc{:}]';  Rca = vertcat(Rca{:});
[Xc, NUMc, DENc] = pcg_features(Rc);
Xca = nan(n, P.n_aug, size(Xc, 2));
for k = 1:P.n_aug, Xca(:, k, :) = pcg_features(Rca(:, k)); end

% merge
D = [L.D(:, {'rec','label','subject'}); table(E.file, E.label, "cap_" + E.person, 'VariableNames', {'rec','label','subject'})];
Ro = [L.Ro; Rc];  Xo = [L.Xo; Xc];  Xa = cat(1, L.Xa, Xca);  NUM = [L.NUMo; NUMc];  DEN = [L.DENo; DENc];
fprintf('Dataset %d + board %d records (%d people)\n', height(L.D), n, numel(unique(E.person)));

% patient-wise CV: dataset-only training vs combined training, tested on board captures
y = D.label;  valid = [Ro.valid]';  isCap = (1:height(D))' > height(L.D);
grid = struct('splits', {1, 2, 3}, 'leaf', {20, 15, 15}, 'feat', {P.tree_feat});
pr = zeros(height(D), 1);
fold = pcg_group_folds(D.subject, y, P.cv_folds, P.seed);
for f = 1:P.cv_folds
    tr = fold ~= f;  te = fold == f;
    m = pcg_train_tree(Xo(tr,:), Xa(tr,:,:), y(tr), grid(1));
    pr(te) = pcg_tree_predict(pcg_tree_compile(m, P), NUM(te,:), DEN(te,:), valid(te), P);
end
Mc = pcg_metrics(y(isCap), pr(isCap));  Ma = pcg_metrics(y, pr);
fprintf('Patient-wise CV | all: balanced %.1f%% | board captures only: sens %.1f%% spec %.1f%%\n', ...
    100*Ma.bacc, 100*Mc.sens, 100*Mc.spec);

% final model: all data
final = pcg_train_tree(Xo, Xa, y, grid(1));
T = pcg_tree_compile(final, P);
view(final, 'Mode', 'text');
save(fullfile(P.results_dir, 'final_model.mat'), 'final', 'T', '-append');
fprintf('New model saved. Next: run_03_export_hardware, then scripts/run_sim.sh in Vivado\n');
