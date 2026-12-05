%% run_03_export_hardware.m
% Export the final model and golden vectors to the Vivado project.
% Golden records: 3 murmur + 2 no murmur (one abnormal) + 1 invalid segmentation
startup_pcg;
P = pcg_config();
L = load(P.cache_file);
M = load(fullfile(P.results_dir, 'final_model.mat'), 'T');
F = pcg_design_filters(P);
D = L.D;  v = [L.Ro.valid]';
pick = @(mask, k) find(mask, k, 'first');
g = [pick(v & D.label==1, 3); pick(v & D.group=="neg_normal", 1); ...
     pick(v & D.group=="neg_abnormal_no_murmur", 1); pick(~v, 1)];
pcg_export_hardware(P, F, M.T, D, L.Ro, L.NUMo, L.DENo, g);
fprintf('Golden records: %s\n', strjoin(D.rec(g), ', '));
