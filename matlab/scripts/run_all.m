%% run_all.m  - whole flow, start to finish
%   1) 474 records + augmented copies -> bit-exact features (results/feature_cache.mat)
%   2) honest patient-wise nested CV + final model (results/final_model.mat)
%   3) export to Vivado: taps, parameter package, tree table, golden vectors
%   4) Vivado XSim tests (bit-exact comparison)
%   5) result figures (results/figures)
startup_pcg;
run_01_build_cache;
run_02_train_evaluate;
run_03_export_hardware;
run_04_verify_hdl;
run_05_report;
