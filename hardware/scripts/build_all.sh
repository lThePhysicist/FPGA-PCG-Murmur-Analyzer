#!/usr/bin/env bash
# ===================================================================
#  PCG mic board: schematic + PCB + routing + checks + production
#  files (Linux version of build_all.bat). Run: scripts/build_all.sh
#  Needs: KiCad 10 (pcbnew in system python3), java (for Freerouting)
# ===================================================================
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"; cd "$ROOT"
mkdir -p check

echo "[1/7] Sematik"
python3 scripts/gen_sch.py
kicad-cli sch erc --severity-all --exit-code-violations --format json -o check/erc.json FPGA_PCG_Analyzer.kicad_sch \
  || { echo "ERC FAILED"; exit 1; }
kicad-cli sch export netlist --format kicadsexpr -o check/schematic.net FPGA_PCG_Analyzer.kicad_sch >/dev/null

echo "[2-5/7] Placement, routing, GND pour, DRC and design checks (until clean)"
python3 scripts/route_until_clean.py || { echo "KONTROLLER GECMEDI"; exit 1; }

echo "[6/7] Production files (Gerber, drill, BOM, CPL)"
bash scripts/export_fab.sh

echo "[7/7] Done. Order package: production/"
