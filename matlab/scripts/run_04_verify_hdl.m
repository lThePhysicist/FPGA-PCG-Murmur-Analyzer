%% run_04_verify_hdl.m
% Run the Vivado simulations (XSim) from MATLAB and print the summary.
% Tests: tb_tree_classifier (474 records), tb_pcg_core (6 golden records, bit-exact),
%        tb_pcg_top (full system incl. SPI + UART + LEDs).
startup_pcg;
P = pcg_config();
bat = fullfile(P.vivado_root, 'scripts', 'run_sim.bat');
fprintf('Running simulations (a few minutes)...\n');
[st, out] = system(['"' bat '"']);
disp(out(max(1, end-2500):end));
summary = fileread(fullfile(P.vivado_root, 'sim_out', 'SUMMARY.txt'));
nPass = count(summary, '[PASS]');  nFail = count(summary, '[FAIL]');
fprintf('\n>> %d tests passed, %d failed\n', nPass, nFail);
