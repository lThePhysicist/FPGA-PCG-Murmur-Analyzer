function P = pcg_config()
%PCG_CONFIG  The ONE parameter source of the project.
%   The MATLAB golden model, the ML code and the Vivado design all read
%   their values from here. Hardware constants are written to
%   hdl/rtl/pcg_params_pkg.sv by pcg_export_hardware; nothing is copied by hand.

%% Paths
P.root        = fileparts(fileparts(mfilename('fullpath')));
P.data_dir    = fullfile(P.root, 'data');
P.wav_dir     = fullfile(P.data_dir, 'training-b');
P.label_csv   = fullfile(P.data_dir, 'training_b_murmur_labels.csv');
P.appendix_csv= fullfile(P.data_dir, 'Online Appendix_training set.csv');
P.results_dir = fullfile(P.root, 'results');
P.cache_file  = fullfile(P.results_dir, 'feature_cache.mat');
P.vivado_root = fullfile(P.root, '..', '..', 'Vivado_Projects', 'FPGA_PCG_Analyzer');  % ~/Projects/Vivado_Projects/...
P.hdl_rtl     = fullfile(P.vivado_root, 'hdl', 'rtl');
P.hdl_mem     = fullfile(P.vivado_root, 'hdl', 'mem');
P.sim_data    = fullfile(P.vivado_root, 'sim_data');

%% Sampling and measurement (same as the board)
P.fs          = 2000;        % Hz, spi_master 2 kHz
P.adc_bits    = 12;          % MCP3201
P.measure_s   = 8;           % MEASURE state length (s) = record length in the dataset
P.ignore_s    = 2;           % IGNORE state (stethoscope placement noise)
P.n_measure   = P.measure_s * P.fs;
P.analog_model= true;        % apply the rev 2 board's analog filter to the dataset (pcg_analog_frontend)
P.n_vote      = 3;           % majority vote over consecutive measurements on the board
P.fallback_invalid = true;   % decide even with poor segmentation, LD2 = low confidence (explore_improvements.py, variant G)

%% Recordings captured with my own board (pcg_uart_capture -> results/captures)
P.capture_dir = fullfile(P.results_dir, 'captures');
P.capture_csv = fullfile(P.capture_dir, 'labels.csv');   % file,label,person

%% FIR filters (window method, Hamming)
P.fir_order   = 128;         % 129 taps
P.band_s      = [20 100];    % S1/S2 band
P.band_m      = [100 400];   % murmur band
P.coef_frac   = 15;          % Q15 taps
P.fir_shift   = 12;          % FIR output >>> 12 (width reduction)

%% Envelope
P.W           = 100;         % 50 ms moving sum
P.env_shift   = 4;           % envelope >> 4 (BRAM width)

%% Peak tracking and segmentation (in samples)
P.skip        = 1000;        % 0.5 s transient
P.M           = 440;         % 0.22 s refractory (0.3 s missed S2 at high heart rates; explore_segmentation.m)
P.marg        = 200;         % 0.1 s window margin
P.minLen      = 80;          % 40 ms shortest window
P.sysMin      = 200;         % 0.10 s
P.sysMax      = 1000;        % 0.5 s
P.diaMax      = 2400;        % 1.2 s
P.split0      = 720;         % systole/diastole threshold for the first interval (0.36 s)
P.decShift    = 8;           % pkref <- pkref - pkref>>8
P.thrNum      = 13;          % threshold = pkref*13>>5 (~0.41)
P.thrShift    = 5;
P.pkShift     = 2;           % pkMean exponential average alpha = 1/4
P.aggShift    = 3;           % EsE/EdE/EsS exponential average alpha = 1/8
P.murNum      = 3;           % "murmur beat": mean*2 > EdE*3  (1.5x)
P.murDen      = 2;
P.minSys      = 2;           % valid record: >=2 systole and >=2 diastole windows
P.minDia      = 2;

%% Decision tree hardware representation
P.thr_frac    = 16;          % Q16 thresholds: num*2^16 < den*K
P.max_nodes   = 31;          % max nodes the hardware template allows
P.tree_feat   = [1 2 3 4];   % R_sd, R_sp, R_ss, R_mf. 4 features once M = 0.22 s fixed segmentation
                             % better than 2 features in patient-wise CV (explore_improvements.py: 65.4% -> 67.4%)

%% Machine learning / evaluation
P.final_model = "rule";      % "rule": two-threshold rule (best in CV, 5 nodes) | "tree": augmented decision tree
P.cv_folds    = 5;           % patient (subject) wise folds
P.cv_repeats  = 10;          % repeats with different seeds
P.inner_folds = 4;           % inner CV (hyperparameter selection)
P.n_aug       = 6;           % augmented copies per record (training folds only)
P.seed        = 1;
end
