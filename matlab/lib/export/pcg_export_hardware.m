function pcg_export_hardware(P, F, T, D, Ro, NUM, DEN, goldenIdx)
%PCG_EXPORT_HARDWARE  One-way, automatic MATLAB -> Vivado export.
%   Generated files (do NOT edit, rewritten on every run):
%     hdl/mem/coeffs_s.mem, coeffs_m.mem    Q15 FIR taps
%     hdl/rtl/pcg_params_pkg.sv             all hardware constants + decision tree table
%     sim_data/<record>/...                 bit-exact golden vectors (tb_pcg_core)
%     sim_data/classifier_vectors.txt       features + expected decision for 474 records
mk = @(d) ~isfolder(d) && mkdir(d);
mk(P.hdl_mem); mk(P.hdl_rtl); mk(P.sim_data);

%% 1) Taps
writelines(compose('%04X', mod(F.qS, 65536)), fullfile(P.hdl_mem, 'coeffs_s.mem'));
writelines(compose('%04X', mod(F.qM, 65536)), fullfile(P.hdl_mem, 'coeffs_m.mem'));

%% 2) Parameter package
nn = numel(T.node);
arr = @(v) ['''{' strjoin(compose('%d', v), ', ') '}'];
L = {};
L{end+1} = '// ============================================================';
L{end+1} = '// OTOMATIK URETILDI: MATLAB pcg_export_hardware.m  -- ELLE DUZENLEMEYIN';
L{end+1} = sprintf('// Source: config/pcg_config.m | date %s', char(datetime('now','Format','yyyy-MM-dd HH:mm')));
L{end+1} = '// ============================================================';
L{end+1} = 'package pcg_params_pkg;';
L{end+1} = '  // ---- sampling / measurement ----';
add = @(name, val, c) sprintf('  localparam int %-10s = %d;%s', name, val, c);
L{end+1} = add('CLK_HZ', 100e6, '');
L{end+1} = add('FS', P.fs, '   // Hz');
L{end+1} = add('N_MEASURE', P.n_measure, '   // samples per measurement');
L{end+1} = add('IGNORE_S', P.ignore_s, '   // s');
L{end+1} = add('ADC_BITS', P.adc_bits, '');
L{end+1} = add('N_VOTE', P.n_vote, '   // measurements in the majority vote');
L{end+1} = add('FALLBACK', double(isfield(P,'fallback_invalid') && P.fallback_invalid), '   // 1: decide even with poor segmentation (low_conf)');
L{end+1} = '  // ---- FIR / envelope ----';
L{end+1} = add('TAPS', P.fir_order + 1, '');
L{end+1} = add('FIR_SHIFT', P.fir_shift, '');
L{end+1} = add('ENV_W', P.W, '');
L{end+1} = add('ENV_SHIFT', P.env_shift, '');
L{end+1} = '  // ---- peak tracking / segmentation ----';
for nm = {'skip','M','marg','minLen','sysMin','sysMax','diaMax','split0','decShift','thrNum','thrShift','pkShift','aggShift','murNum','murDen','minSys','minDia'}
    L{end+1} = add(upper(nm{1}), P.(nm{1}), ''); %#ok<AGROW>
end
L{end+1} = '  // ---- decision tree (feature: 1 R_sd=EsE/EdE, 2 R_sp=EsE/pkMean, 3 R_ss=EsE/EsS, 4 R_mf=nMur/nS) ----';
L{end+1} = '  //      node: num*2^THR_FRAC < den*K  ->  LEFT, else RIGHT; FEAT=0 means leaf (CLS)';
L{end+1} = add('THR_FRAC', P.thr_frac, '');
L{end+1} = add('TREE_N', nn, '');
L{end+1} = sprintf('  localparam int TREE_FEAT  [0:TREE_N-1] = %s;', arr([T.node.feat]));
L{end+1} = sprintf('  localparam longint TREE_K [0:TREE_N-1] = %s;', arr([T.node.K]));
L{end+1} = sprintf('  localparam int TREE_LEFT  [0:TREE_N-1] = %s;', arr(max(0,[T.node.left]-1)));
L{end+1} = sprintf('  localparam int TREE_RIGHT [0:TREE_N-1] = %s;', arr(max(0,[T.node.right]-1)));
L{end+1} = sprintf('  localparam int TREE_CLS   [0:TREE_N-1] = %s;', arr([T.node.cls]));
L{end+1} = 'endpackage';
writelines(string(L), fullfile(P.hdl_rtl, 'pcg_params_pkg.sv'));

%% 3) Classifier vectors for all records (tb_classifier)
valid = [Ro.valid]';
yhat = pcg_tree_predict(T, NUM, DEN, valid, P);
fid = fopen(fullfile(P.sim_data, 'classifier_vectors.txt'), 'w');
for i = 1:numel(Ro)
    r = Ro(i);
    fprintf(fid, '%d %d %d %d %d %d %d %d %d\n', r.valid, r.EsE, r.EdE, r.EsS, r.pkMean, r.nMur, r.nS, r.nD, yhat(i));
end
fclose(fid);

%% 4) Golden records (all internal signals)
list = strings(0);
for i = goldenIdx(:)'
    [x, ~] = audioread(D.wav(i));
    R = pcg_chain(pcg_adc(x, P), F, P, true);
    od = fullfile(P.sim_data, D.rec(i));  mk(od);
    writelines(compose('%04X', mod(R.xq, 65536)), fullfile(od, 'input.hex'));
    wr = @(nm, v) writelines(compose('%d', v), fullfile(od, nm));
    wr('fir_s.txt', R.yS); wr('fir_m.txt', R.yM); wr('env_s.txt', R.eS); wr('env_m.txt', R.eM);
    writematrix(R.events(:, 1:6), fullfile(od, 'events.txt'), 'Delimiter', ' ');
    y1 = pcg_tree_predict(T, NUM(i,:), DEN(i,:), R.valid, P);
    writelines(sprintf('%d %d %d %d %d %d %d %d %d', R.valid, R.EsE, R.EdE, R.EsS, R.pkMean, R.nMur, R.nS, R.nD, y1), ...
        fullfile(od, 'final.txt'));
    writelines(sprintf('%d %d %d', R.bpm, R.gapCnt, R.gapSum), fullfile(od, 'bpm.txt'));
    list(end+1) = sprintf('%s %d %d %d', D.rec(i), D.label(i), R.n, size(R.events,1)); %#ok<AGROW>
end
writelines(list, fullfile(P.sim_data, 'records.txt'));
fprintf('Hardware files written: %s\n', P.vivado_root);
end
