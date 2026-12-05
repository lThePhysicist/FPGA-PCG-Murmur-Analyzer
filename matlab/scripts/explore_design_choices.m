%% explore_design_choices.m  - design choice: window statistic type (mean/median/beat pair)
startup_pcg;
P = pcg_config();
D = pcg_load_dataset(P);  y = D.label;  n = height(D);
F = pcg_design_filters(P);
Ro = cell(n,1);
parfor i = 1:n
    Ro{i} = pcg_chain(pcg_adc(audioread(D.wav(i)), P), F, P);
end
Ro = [Ro{:}]';  v = [Ro.valid]';
names = {'ema_sd','ema_sp','med_sd','med_sp','pair_med','pair_q25','trim_sd','med_ss','frac15','frac20','minsys_maxdia'};
Z = nan(n, numel(names));
for i = 1:n
    if ~v(i), continue; end
    ev = Ro(i).events;  t = ev(:,2);  mM = ev(:,5);  mS = ev(:,6);
    es = mM(t==1); ed = mM(t==2); ss = mS(t==1);
    pk = Ro(i).pkMean;
    % consecutive systole -> diastole pairs
    pr = [];
    for k = 1:numel(t)-1
        if t(k)==1 && t(k+1)==2, pr(end+1) = mM(k)/max(1,mM(k+1)); end %#ok<AGROW>
    end
    if isempty(pr), pr = median(es)/median(ed); end
    Z(i,:) = [Ro(i).EsE/Ro(i).EdE, Ro(i).EsE/pk, median(es)/median(ed), median(es)/pk, ...
        median(pr), quantile(pr,0.25), trimmean(es,40)/trimmean(ed,40), median(es)/median(ss), ...
        mean(es > 1.5*median(ed)), mean(es > 2*median(ed)), min(es)/max(ed)];
end
for j = 1:numel(names)
    [~,~,~,auc] = perfcurve(y(v), Z(v,j), 1);
    fprintf('%-14s AUC %.3f\n', names{j}, auc);
end
% combinations: patient-wise CV, small tree
sets = {[1 2], [3 4], [3 4 5], [5 4 8], [3 4 5 8 9], [1 2 3 4 5 8 9]};
for s = 1:numel(sets)
    use = sets{s};  bac = zeros(10,1); se = bac; sp = bac;
    for r = 1:10
        fold = pcg_group_folds(D.subject, y, 5, r);  p = zeros(n,1);
        for f = 1:5
            tr = fold~=f & v; te = fold==f & v;
            m = fitctree(Z(tr,use), y(tr), 'MaxNumSplits', 3, 'MinLeafSize', 15, 'Prior', 'uniform');
            p(te) = predict(m, Z(te,use));
        end
        M = pcg_metrics(y, p);  bac(r) = M.bacc; se(r)=M.sens; sp(r)=M.spec;
    end
    fprintf('set %-20s bacc %.3f sens %.3f spec %.3f\n', strjoin(names(use),','), mean(bac), mean(se), mean(sp));
end
