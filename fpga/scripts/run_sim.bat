@echo off
REM ==================================================================
REM  Command-line simulations (Vivado XSim). Usage:
REM     scripts\run_sim.bat            -> all tests
REM  Output: sim_out\*.log and sim_out\SUMMARY.txt
REM  Run MATLAB run_03_export_hardware first (mem + package + golden vectors)
REM ==================================================================
setlocal enabledelayedexpansion
set VIV=C:\AMDDesignTools\2026.1\Vivado\bin
set ROOT=%~dp0..
set OUT=%ROOT%\sim_out
if not exist "%OUT%" mkdir "%OUT%"
cd /d "%OUT%"
copy /y "%ROOT%\hdl\mem\*.mem" . >nul

set RTL=%ROOT%\hdl\rtl
call "%VIV%\xvlog.bat" -sv --nolog "%RTL%\pcg_params_pkg.sv" "%RTL%\spi_adc_mcp3201.sv" "%RTL%\fir_seq.sv" "%RTL%\env_ma.sv" "%RTL%\peak_track.sv" "%RTL%\bpm_calc.sv" "%RTL%\feature_acc.sv" "%RTL%\tree_classifier.sv" "%RTL%\pcg_core.sv" "%RTL%\uart_tx.sv" "%RTL%\data_logger.sv" "%RTL%\seg7_display.sv" "%RTL%\debounce.sv" "%RTL%\pcg_top.sv" "%ROOT%\hdl\tb\mcp3201_model.sv" "%ROOT%\hdl\tb\tb_pcg_core.sv" "%ROOT%\hdl\tb\tb_tree_classifier.sv" "%ROOT%\hdl\tb\tb_pcg_top.sv" > xvlog.log 2>&1
if errorlevel 1 ( type xvlog.log & exit /b 1 )

for %%T in (tb_pcg_core tb_tree_classifier tb_pcg_top) do (
  call "%VIV%\xelab.bat" --nolog -debug off -s %%T_snap work.%%T > xelab_%%T.log 2>&1
  if errorlevel 1 ( type xelab_%%T.log & exit /b 1 )
)

echo ===== PCG simulasyon ozeti ===== > SUMMARY.txt
call "%VIV%\xsim.bat" tb_tree_classifier_snap -R --nolog > sim_tree.log 2>&1
findstr /c:"RESULT" /c:"ERR" sim_tree.log >> SUMMARY.txt

for /f "tokens=1" %%R in (%ROOT%\sim_data\records.txt) do (
  call "%VIV%\xsim.bat" tb_pcg_core_snap -R --nolog --testplusarg "REC=../sim_data/%%R" > sim_core_%%R.log 2>&1
  findstr /c:"RESULT" /c:"ERR" sim_core_%%R.log >> SUMMARY.txt
)

REM full system: murmur, normal and invalid (Err) records
REM first murmur, first normal and the invalid record (last line of records.txt)
set INV=
for /f "tokens=1" %%R in (%ROOT%\sim_data\records.txt) do set INV=%%R
for %%R in (b0008 b0001 !INV!) do (
  call "%VIV%\xsim.bat" tb_pcg_top_snap -R --nolog --testplusarg "REC=../sim_data/%%R" > sim_top_%%R.log 2>&1
  findstr /c:"RESULT" /c:"ERR" /c:"UART summary" sim_top_%%R.log >> SUMMARY.txt
)
type SUMMARY.txt
endlocal
