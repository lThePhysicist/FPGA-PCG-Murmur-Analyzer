@echo off
REM ===================================================================
REM  PCG mic board: schematic + PCB + routing + checks + production
REM  files. Run from the project root:  scripts\build_all.bat
REM ===================================================================
setlocal
set ROOT=%~dp0..
set KI=C:\Users\mertk\AppData\Local\Programs\KiCad\10.0\bin
set JAVA=C:\Program Files\Eclipse Adoptium\jre-25.0.5.8-hotspot\bin\java.exe
cd /d "%ROOT%"
if not exist check mkdir check

echo [1/7] Sematik
python scripts\gen_sch.py || exit /b 1
"%KI%\kicad-cli.exe" sch erc --severity-all --exit-code-violations --format json -o check\erc.json FPGA_PCG_Analyzer.kicad_sch || (echo ERC FAILED & exit /b 1)
"%KI%\kicad-cli.exe" sch export netlist --format kicadsexpr -o check\schematic.net FPGA_PCG_Analyzer.kicad_sch >nul

echo [2-5/7] Placement, routing, GND pour, DRC and design checks (until clean)

python scripts\route_until_clean.py || (echo KONTROLLER GECMEDI & exit /b 1)


echo [6/7] Production files (Gerber, drill, BOM, CPL)
call scripts\export_fab.bat || exit /b 1

echo [7/7] Tamam. Siparis paketi: production\
endlocal
