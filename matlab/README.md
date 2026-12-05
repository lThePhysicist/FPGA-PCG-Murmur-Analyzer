# MATLAB side

Algorithm development, honest evaluation and automatic export to the FPGA project. The MATLAB golden model and the hardware produce **bit-identical** results.

```
startup_pcg.m              adds paths
config/pcg_config.m        single parameter source (MATLAB + hardware)
lib/data/                  dataset labels + patient IDs
lib/dsp/                   FIR design + Q15, ADC model, analog front-end model, bit-exact chain (pcg_chain.m)
lib/ml/                    ratio features, augmentation, patient-wise folds, tree training/compile/predict, metrics
lib/export/                .mem files, pcg_params_pkg.sv, golden vectors
lib/board/                 capture a measurement from the board over UART and check it against MATLAB
scripts/run_all.m          everything, start to finish (run_01 … run_08)
results/figures/           generated figures
```

```matlab
cd matlab; startup_pcg; run_all
C = pcg_uart_capture("/dev/ttyUSB1", pcg_config(), "p01_m1");   % then press BTNU on the board
```

## Evaluation without leakage

* The 474 training-b records come from **104 patients**; folds are patient-wise, so no patient is ever in both training and test.
* Augmentation (±8 % time scaling, random start, 18–35 dB noise, gain) is generated only from training-fold records.
* Model size is chosen by inner CV; the outer loop is repeated with 10 seeds.
* All features are ratios, so they don't depend on mic gain: thresholds learned on the dataset carry over to the board.

Data: PhysioNet/CinC 2016 and CirCor DigiScope 2022 go in `matlab/data/` (not included).
