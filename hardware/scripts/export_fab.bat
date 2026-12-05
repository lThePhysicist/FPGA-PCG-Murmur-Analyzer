@echo off
REM Gerber + drill (JLCPCB) + BOM/CPL + renders -> production\
setlocal
set ROOT=%~dp0..
set KI=C:\Users\mertk\AppData\Local\Programs\KiCad\10.0\bin
cd /d "%ROOT%"
if exist production\gerber rmdir /s /q production\gerber
mkdir production\gerber 2>nul
"%KI%\kicad-cli.exe" pcb export gerbers --layers "F.Cu,B.Cu,F.Paste,F.Silkscreen,B.Silkscreen,F.Mask,B.Mask,Edge.Cuts" --subtract-soldermask --no-x2 --no-netlist -o production\gerber FPGA_PCG_Analyzer.kicad_pcb || exit /b 1
"%KI%\kicad-cli.exe" pcb export drill --format excellon --drill-origin absolute --excellon-units mm --excellon-separate-th --generate-map --map-format gerberx2 -o production\gerber\ FPGA_PCG_Analyzer.kicad_pcb || exit /b 1
powershell -NoProfile -Command "Compress-Archive -Force -Path production\gerber\* -DestinationPath production\FPGA_PCG_Analyzer_gerber.zip" || exit /b 1
"%KI%\python.exe" scripts\make_bom_cpl.py || exit /b 1
"%KI%\kicad-cli.exe" pcb export pdf --layers "F.Cu,F.Silkscreen,F.Fab,Edge.Cuts" --mode-single -o production\pcb_top.pdf FPGA_PCG_Analyzer.kicad_pcb >nul
"%KI%\kicad-cli.exe" pcb export pdf --layers "B.Cu,B.Silkscreen,Edge.Cuts" --mode-single --mirror -o production\pcb_bottom.pdf FPGA_PCG_Analyzer.kicad_pcb >nul
"%KI%\kicad-cli.exe" sch export pdf -o production\schematic.pdf FPGA_PCG_Analyzer.kicad_sch >nul
"%KI%\kicad-cli.exe" pcb render --side top --quality high --width 1600 --height 1000 -o production\3d_top.png FPGA_PCG_Analyzer.kicad_pcb >nul 2>&1
"%KI%\kicad-cli.exe" pcb render --side bottom --quality high --width 1600 --height 1000 -o production\3d_bottom.png FPGA_PCG_Analyzer.kicad_pcb >nul 2>&1
copy /y check\report.txt production\check_report.txt >nul
endlocal
