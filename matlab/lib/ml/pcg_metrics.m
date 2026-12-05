function M = pcg_metrics(y, p)
%PCG_METRICS  Confusion matrix and summary metrics (1 = murmur).
y = y(:); p = p(:);
M.TP = sum(y==1 & p==1);  M.TN = sum(y==0 & p==0);
M.FP = sum(y==0 & p==1);  M.FN = sum(y==1 & p==0);
M.sens = M.TP / max(1, M.TP + M.FN);
M.spec = M.TN / max(1, M.TN + M.FP);
M.acc  = (M.TP + M.TN) / numel(y);
M.bacc = (M.sens + M.spec) / 2;
M.ppv  = M.TP / max(1, M.TP + M.FP);
end
