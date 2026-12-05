function T = pcg_rule_tree(th, P)
%PCG_RULE_TREE  Convert the two-threshold rule to a hardware tree table (5 nodes).
%   node 1: R_sd < a ? -> 2 (leaf 0) : -> 3
%   node 3: R_sp < b ? -> 4 (leaf 0) : -> 5 (leaf 1 = MURMUR)
z = struct('feat', 0, 'K', 0, 'left', 0, 'right', 0, 'cls', 0);
node = repmat(z, 5, 1);
node(1) = struct('feat', 1, 'K', round(th(1) * 2^P.thr_frac), 'left', 2, 'right', 3, 'cls', 0);
node(3) = struct('feat', 2, 'K', round(th(2) * 2^P.thr_frac), 'left', 4, 'right', 5, 'cls', 0);
node(5).cls = 1;
S = pcg_feature_spec();
T.node = node;  T.names = {S.name};
end
