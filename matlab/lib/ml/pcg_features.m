function [X, NUM, DEN] = pcg_features(R)
%PCG_FEATURES  Ratio feature matrix from pcg_chain result(s).
%   R: pcg_chain struct array. X(i,j) = NUM(i,j)/DEN(i,j); NaN where invalid.
S = pcg_feature_spec();
n = numel(R);  m = numel(S);
NUM = zeros(n, m);  DEN = zeros(n, m);
for j = 1:m
    NUM(:, j) = [R.(S(j).num)]';
    DEN(:, j) = [R.(S(j).den)]';
end
X = NUM ./ DEN;
X(~[R.valid]', :) = NaN;
X(DEN <= 0) = NaN;
end
