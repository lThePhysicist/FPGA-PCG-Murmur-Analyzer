function mdl = pcg_train_tree(Xo, Xa, y, hp)
%PCG_TRAIN_TREE  Decision tree (CART) training.
%   Xo: [n x m] original record features, Xa: [n x K x m] augmented copies
%   y : [n x 1] labels. Only valid (non-NaN) rows are used.
%   hp.splits, hp.leaf : tree size (MaxNumSplits, MinLeafSize)
%   hp.feat            : feature columns to use
%   Prior 'uniform': both classes weighted equally -> the smaller murmur class isn't drowned out.
S = pcg_feature_spec();
[n, K, m] = size(Xa);
X = Xo;  Y = y(:);
for k = 1:K
    X = [X; reshape(Xa(:, k, :), n, m)]; %#ok<AGROW>
    Y = [Y; y(:)];                 %#ok<AGROW>
end
fs = hp.feat;
X = X(:, fs);
ok = all(~isnan(X), 2);
mdl = fitctree(X(ok,:), Y(ok), 'PredictorNames', {S(fs).name}, ...
    'MaxNumSplits', hp.splits, 'MinLeafSize', hp.leaf, ...
    'Prior', 'uniform', 'ClassNames', [0 1], 'Prune', 'off');
end
