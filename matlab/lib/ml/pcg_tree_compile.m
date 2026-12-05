function T = pcg_tree_compile(mdl, P, t)
%PCG_TREE_COMPILE  Convert a fitctree model to the hardware table.
%   T.node(i): feat (1..m, 0=leaf), K (Q16 threshold), left, right, cls
%   Decision rule (same as hardware):  num*2^16 < den*K  -> left child
S = pcg_feature_spec();
names = {S.name};
nn = numel(mdl.CutPredictor);
assert(nn <= P.max_nodes, 'Tree too big for the hardware template (%d nodes)', nn);
%   t (optional): leaf decision p(murmur) > t (threshold shift). Default is
%   the tree's own class. Only leaf labels change; hardware is the same.
if nargin < 3 || t == 0.5
    cls = str2double(string(mdl.NodeClass));
else
    cls = double(mdl.ClassProbability(:, 2) > t);
end
node = repmat(struct('feat',0,'K',0,'left',0,'right',0,'cls',0), nn, 1);
for i = 1:nn
    node(i).cls = cls(i);
    if mdl.Children(i,1) > 0
        node(i).feat  = find(strcmp(names, mdl.CutPredictor{i}));
        node(i).K     = round(mdl.CutPoint(i) * 2^P.thr_frac);
        node(i).left  = mdl.Children(i,1);
        node(i).right = mdl.Children(i,2);
    end
end
T.node = node;
T.names = names;
end
