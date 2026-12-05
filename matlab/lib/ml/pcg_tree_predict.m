function y = pcg_tree_predict(T, NUM, DEN, valid, P)
%PCG_TREE_PREDICT  SAME integer decision as hardware: num*2^16 < den*K -> left.
%   Invalid records (poor segmentation) give y = 0 (no alarm);
%   the board also shows "Err".
%   P.fallback_invalid = true: decide even with poor segmentation (if denominators > 0)
%   (explore_improvements: balanced accuracy +2, sensitivity +7 points).
%   Off by default so the "Err" path in pcg_core stays bit-exact.
n = size(NUM, 1);  y = zeros(n, 1);
fb = isfield(P, 'fallback_invalid') && P.fallback_invalid;
for r = 1:n
    if ~valid(r) && ~(fb && all(DEN(r, 1:2) > 0)), continue; end
    i = 1;
    while T.node(i).feat > 0
        f = T.node(i).feat;
        if NUM(r,f) * 2^P.thr_frac < DEN(r,f) * T.node(i).K
            i = T.node(i).left;
        else
            i = T.node(i).right;
        end
    end
    y(r) = T.node(i).cls;
end
end
