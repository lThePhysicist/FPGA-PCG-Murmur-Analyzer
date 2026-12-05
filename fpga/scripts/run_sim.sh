#!/usr/bin/env bash
# ==================================================================
#  Command-line simulations (Vivado XSim) - Linux version of run_sim.bat
#  Usage:   scripts/run_sim.sh            -> all tests
#  Output:  sim_out/*.log and sim_out/SUMMARY.txt
#  Run MATLAB run_03_export_hardware first (mem + package + golden vectors)
#  Vivado must be on PATH:  source <install>/Vivado/settings64.sh
# ==================================================================
set -euo pipefail
command -v xvlog >/dev/null || { echo "xvlog not found: source <install>/Vivado/settings64.sh first"; exit 1; }
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
OUT="$ROOT/sim_out"; RTL="$ROOT/hdl/rtl"; TB="$ROOT/hdl/tb"
mkdir -p "$OUT"; cd "$OUT"
cp -f "$ROOT"/hdl/mem/*.mem .

xvlog -sv --nolog "$RTL/pcg_params_pkg.sv" "$RTL/spi_adc_mcp3201.sv" "$RTL/fir_seq.sv" "$RTL/env_ma.sv" \
  "$RTL/peak_track.sv" "$RTL/bpm_calc.sv" "$RTL/feature_acc.sv" "$RTL/tree_classifier.sv" "$RTL/pcg_core.sv" \
  "$RTL/uart_tx.sv" "$RTL/data_logger.sv" "$RTL/seg7_display.sv" "$RTL/debounce.sv" "$RTL/pcg_top.sv" \
  "$TB/mcp3201_model.sv" "$TB/tb_pcg_core.sv" "$TB/tb_tree_classifier.sv" "$TB/tb_pcg_top.sv" > xvlog.log 2>&1 \
  || { cat xvlog.log; exit 1; }

for T in tb_pcg_core tb_tree_classifier tb_pcg_top; do
  xelab --nolog -debug off -s "${T}_snap" "work.$T" > "xelab_$T.log" 2>&1 || { cat "xelab_$T.log"; exit 1; }
done

pick(){ grep -E "$1" "$2" || true; }
echo "===== PCG simulation summary =====" > SUMMARY.txt
xsim tb_tree_classifier_snap -R --nolog > sim_tree.log 2>&1 || true
pick 'RESULT|ERR' sim_tree.log >> SUMMARY.txt

RECS=$(tr -d '\r' < "$ROOT/sim_data/records.txt" | awk 'NF{print $1}')
for R in $RECS; do
  xsim tb_pcg_core_snap -R --nolog --testplusarg "REC=../sim_data/$R" > "sim_core_$R.log" 2>&1 || true
  pick 'RESULT|ERR' "sim_core_$R.log" >> SUMMARY.txt
done

# full system: first murmur, first normal and the invalid record (last line of records.txt)
INV=$(echo "$RECS" | tail -n1)
for R in b0008 b0001 "$INV"; do
  xsim tb_pcg_top_snap -R --nolog --testplusarg "REC=../sim_data/$R" > "sim_top_$R.log" 2>&1 || true
  pick 'RESULT|ERR|UART summary' "sim_top_$R.log" >> SUMMARY.txt
done
cat SUMMARY.txt
