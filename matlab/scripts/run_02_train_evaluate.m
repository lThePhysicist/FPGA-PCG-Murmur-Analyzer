%% run_02_train_evaluate.m
% Honest evaluation that measures overfitting:
%   * Outer loop: PATIENT-wise stratified 5 folds, repeated with 10 seeds
%   * Inner loop: patient-wise 4 folds again -> tree size (splits, leaf)
%   * Augmentation is generated ONLY from records in the training folds
%   * Test folds hold only original records, same integer decision as hardware
% Compared with: (a) two-threshold rule, (b) the old method (record-wise split +
% CV after augmentation = leakage) -> shows why that score was inflated.
% Finally the model is trained on all data -> results/final_model.mat
startup_pcg;
P = pcg_config();
L = load(P.cache_file);
D = L.D;  y = D.label;  n = numel(y);
valid = [L.Ro.valid]';
Xo = L.Xo;  Xa = L.Xa;  NUM = L.NUMo;  DEN = L.DENo;
S = pcg_feature_spec();
sp = [1 2 3 4 6 8];  lf = [20 20 15 15 10 10];
grid = struct('splits', num2cell(sp), 'leaf', num2cell(lf), 'feat', {P.tree_feat});

%% 1) Per-feature separability (AUC, valid records)
fprintf('\n=== Single-feature AUC (%d valid records) ===\n', sum(valid));
for j = 1:numel(S)
    [~,~,~,auc] = perfcurve(y(valid), Xo(valid,j), 1);
    fprintf('  %-5s AUC = %.3f   (%s)\n', S(j).name, auc, S(j).desc);
end

%% 2) Nested, patient-wise CV
R = P.cv_repeats;  K = P.cv_folds;
res = struct('tree', [], 'rule', [], 'tree_noaug', []);
predAll = zeros(n, R);  hpChosen = zeros(R*K, 1);
pRule = zeros(n, R);  pNoAug = zeros(n, R);
for r = 1:R
    fold = pcg_group_folds(D.subject, y, K, P.seed + r);
    for f = 1:K
        tr = fold ~= f;  te = fold == f;
        % --- size selection by inner CV ---
        inner = pcg_group_folds(D.subject(tr), y(tr), P.inner_folds, 100*r + f);
        idx = find(tr);  best = -inf;  bi = 1;
        for g = 1:numel(grid)
            pin = zeros(numel(idx), 1);
            for q = 1:P.inner_folds
                a = idx(inner ~= q);  b = idx(inner == q);
                m = pcg_train_tree(Xo(a,:), Xa(a,:,:), y(a), grid(g));
                T = pcg_tree_compile(m, P);
                pin(inner == q) = pcg_tree_predict(T, NUM(b,:), DEN(b,:), valid(b), P);
            end
            M = pcg_metrics(y(idx), pin);
            if M.bacc > best + 1e-9, best = M.bacc; bi = g; end
        end
        hpChosen((r-1)*K + f) = bi;
        % --- dis egitim / test ---
        m = pcg_train_tree(Xo(tr,:), Xa(tr,:,:), y(tr), grid(bi));
        T = pcg_tree_compile(m, P);
        predAll(te, r) = pcg_tree_predict(T, NUM(te,:), DEN(te,:), valid(te), P);
        % --- same tree without augmentation (what augmentation adds) ---
        m0 = pcg_train_tree(Xo(tr,:), zeros(sum(tr),0,numel(S)), y(tr), grid(bi));
        pNoAug(te, r) = pcg_tree_predict(pcg_tree_compile(m0, P), NUM(te,:), DEN(te,:), valid(te), P);
        % --- two-threshold rule (R_sd, R_sp), Youden J ---
        % --- two-threshold rule (R_sd, R_sp), Youden J; hardware table + integer decision ---
        Tr = pcg_rule_fit(Xo(tr,:), y(tr), valid(tr), P);
        pRule(te, r) = pcg_tree_predict(Tr, NUM(te,:), DEN(te,:), valid(te), P);
    end
    fprintf('repeat %2d/%d  bacc=%.3f\n', r, R, pcg_metrics(y, predAll(:,r)).bacc);
end
res.tree = summarize(y, predAll);
res.tree_noaug = summarize(y, pNoAug);
res.rule = summarize(y, pRule);

%% 3) Old leaky method (for comparison only)
leak = zeros(n, R);
for r = 1:R
    rs = RandStream('mt19937ar', 'Seed', 500 + r);
    fold = mod(randperm(rs, n), K)' + 1;     % record-wise, ignores patients
    for f = 1:K
        tr = fold ~= f;  te = fold == f;
        m = pcg_train_tree(Xo(tr,:), Xa(tr,:,:), y(tr), grid(end));
        leak(te, r) = pcg_tree_predict(pcg_tree_compile(m, P), NUM(te,:), DEN(te,:), valid(te), P);
    end
end
res.leaky_record_split = summarize(y, leak);

fprintf('\n=== Patient-wise nested CV (%d repeats x %d folds), all 474 records ===\n', R, K);
fprintf('  (invalid segmentation counted as no alarm; the board shows "Err")\n');
show('Decision tree + augmentation', res.tree);
show('Decision tree, no augmentation', res.tree_noaug);
show('Two-threshold rule', res.rule);
show('OLD: record-wise split', res.leaky_record_split);
fprintf('Inner-CV chosen sizes (splits): %s\n', mat2str(arrayfun(@(i) grid(i).splits, hpChosen)'));

%% 4) Final model: all data. P.final_model = "tree" (augmented tree) or "rule" (two thresholds)
bi = mode(hpChosen);
final = pcg_train_tree(Xo, Xa, y, grid(bi));
if isfield(P, 'final_model') && P.final_model == "rule"
    [T, th] = pcg_rule_fit(Xo, y, valid, P);
    fprintf('\nFinal model: TWO-THRESHOLD RULE  R_sd > %.4f AND R_sp > %.4f (CV %.3f)\n', th(1), th(2), res.rule.bacc);
    cvb = res.rule.bacc;
else
    T = pcg_tree_compile(final, P);
    fprintf('\nFinal model: MaxNumSplits=%d MinLeaf=%d, %d nodes\n', grid(bi).splits, grid(bi).leaf, numel(T.node));
    view(final, 'Mode', 'text');
    cvb = res.tree.bacc;
end
pTrain = pcg_tree_predict(T, NUM, DEN, valid, P);
Mt = pcg_metrics(y, pTrain);
fprintf('bacc on training data=%.3f (CV %.3f -> gap = overfit)\n', Mt.bacc, cvb);
save(fullfile(P.results_dir, 'final_model.mat'), 'final', 'T', 'res', 'grid', 'bi', 'predAll', 'pRule');
save(fullfile(P.results_dir, 'cv_results.mat'), 'res');

%% ---------------------------------------------------------------
function s = summarize(y, pred)
    R = size(pred, 2);  v = zeros(R, 4);
    for r = 1:R
        M = pcg_metrics(y, pred(:,r));  v(r,:) = [M.sens M.spec M.bacc M.acc];
    end
    s.sens = mean(v(:,1)); s.spec = mean(v(:,2)); s.bacc = mean(v(:,3)); s.acc = mean(v(:,4));
    s.sd = std(v);  s.all = v;
    s.M = pcg_metrics(y, round(mean(pred, 2)) > 0.5);  % majority vote
end

function show(name, s)
    fprintf('  %-26s sens %.1f%% (+-%.1f) | spec %.1f%% (+-%.1f) | bacc %.1f%% | acc %.1f%%\n', ...
        name, 100*s.sens, 100*s.sd(1), 100*s.spec, 100*s.sd(2), 100*s.bacc, 100*s.acc);
end
