function [T, th] = pcg_rule_fit(Xtr, ytr, vtr, P)
%PCG_RULE_FIT  Two-threshold rule: R_sd > a AND R_sp > b -> MURMUR.
%   Thresholds are grid-searched on the training records to maximise
%   Youden J (sens + spec), validly segmented records only.
%   Returned as a decision tree hardware table (5 nodes) ->
%   SAME integer decision as tree_classifier.sv and pcg_tree_predict; RTL unchanged.
a = Xtr(vtr, 1);  b = Xtr(vtr, 2);  yy = ytr(vtr);
ta = quantile(a, 0.05:0.025:0.95);  tb = [0 quantile(b, 0.05:0.05:0.95)];
best = -inf;  th = [0 0];
for i = 1:numel(ta)
    for j = 1:numel(tb)
        q = a > ta(i) & b > tb(j);
        J = mean(q(yy == 1)) + mean(~q(yy == 0));
        if J > best, best = J; th = [ta(i) tb(j)]; end
    end
end
T = pcg_rule_tree(th, P);
end
