function fold = pcg_group_folds(subject, label, k, seed)
%PCG_GROUP_FOLDS  Patient (subject) wise, stratified k-fold split.
%   All records of a patient land in the same fold -> the test patient
%   was never seen in training (the main rule against overfitting the score).
%   Stratification: a patient counts as positive if any record has a murmur.
[u, ~, g] = unique(subject);
subjLab = accumarray(g, label(:), [], @max);
rs = RandStream('mt19937ar', 'Seed', seed);
sf = zeros(numel(u), 1);
for c = 0:1
    ii = find(subjLab == c);
    ii = ii(randperm(rs, numel(ii)));
    sf(ii) = mod(0:numel(ii)-1, k) + 1;
end
fold = sf(g);
end
