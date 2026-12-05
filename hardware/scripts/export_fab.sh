#!/usr/bin/env bash
# Gerber + drill (JLCPCB) + BOM/CPL + renders -> production/  (Linux version of export_fab.bat)
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"; cd "$ROOT"
PCB=FPGA_PCG_Analyzer.kicad_pcb
rm -rf production/gerber; mkdir -p production/gerber
kicad-cli pcb export gerbers --layers "F.Cu,B.Cu,F.Paste,F.Silkscreen,B.Silkscreen,F.Mask,B.Mask,Edge.Cuts" \
  --subtract-soldermask --no-x2 --no-netlist -o production/gerber "$PCB"
kicad-cli pcb export drill --format excellon --drill-origin absolute --excellon-units mm --excellon-separate-th \
  --generate-map --map-format gerberx2 -o production/gerber/ "$PCB"
rm -f production/FPGA_PCG_Analyzer_gerber.zip
(cd production/gerber && zip -q -r ../FPGA_PCG_Analyzer_gerber.zip .)
python3 scripts/make_bom_cpl.py
kicad-cli pcb export pdf --layers "F.Cu,F.Silkscreen,F.Fab,Edge.Cuts" --mode-single -o production/pcb_top.pdf "$PCB" >/dev/null
kicad-cli pcb export pdf --layers "B.Cu,B.Silkscreen,Edge.Cuts" --mode-single --mirror -o production/pcb_bottom.pdf "$PCB" >/dev/null
kicad-cli sch export pdf -o production/schematic.pdf FPGA_PCG_Analyzer.kicad_sch >/dev/null
kicad-cli pcb render --side top --quality high --width 1600 --height 1000 -o production/3d_top.png "$PCB" >/dev/null 2>&1 || true
kicad-cli pcb render --side bottom --quality high --width 1600 --height 1000 -o production/3d_bottom.png "$PCB" >/dev/null 2>&1 || true
cp -f check/report.txt production/check_report.txt
