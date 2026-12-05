# PCG mic board rev 2 (KiCad 10)

Analog front-end that plugs into the Basys 3 PMOD JB port: electret mic → MCP6002 (×23 gain + 603 Hz Sallen-Key) → MCP3201 12-bit SPI ADC.
Two layers, 52 × 32 mm, all SMD parts on the top side (fits JLCPCB Economic PCBA).

## Files

| File | |
|---|---|
| `FPGA_PCG_Analyzer.kicad_pro` | KiCad project |
| `FPGA_PCG_Analyzer.kicad_sch` | Schematic (ERC clean) |
| `FPGA_PCG_Analyzer.kicad_pcb` | PCB (DRC clean, matches the schematic) |
| `production/FPGA_PCG_Analyzer_gerber.zip` | Gerber + drill files for JLCPCB |
| `production/jlcpcb_bom.csv`, `jlcpcb_cpl.csv` | Assembly BOM (LCSC codes) and placement |
| `production/hand_solder.csv` | The two through-hole parts soldered by hand (J1, J2) |
| `production/schematic.pdf`, `pcb_top.pdf`, `pcb_bottom.pdf`, `3d_top.png`, `3d_bottom.png` | Review drawings |
| `scripts/` | Regenerates everything (`build_all.sh`, Windows: `build_all.bat`) |

The design comes from one table, `scripts/parts_table.py` (part, value, LCSC code, position, pin→net).
`scripts/build_all.sh` rebuilds the schematic, placement, routing (Freerouting, retried until all checks pass),
GND pour, DRC/ERC/parity checks and the production files.

## What the checks enforce

KiCad ERC and DRC with rules tighter than JLCPCB's (0.3 mm track/space, 0.7/0.35 mm vias, 0.4 mm edge clearance),
schematic ↔ PCB parity, power tracks ≥ 0.5 mm, signal tracks ≥ 0.3 mm, no acute track corners,
decoupling caps ≤ 4 mm from the IC pin, SPI lines kept out of the analog area, GND pour on both layers with stitching vias,
J1 pins overhanging the edge by ~7 mm so they reach the Basys 3 socket.

## Assembly

- **J1** (1×6 right-angle header) goes into **PMOD JB**. Pin 1 (square pad) = CS, pin 6 = 3.3 V; match pin 1 with the "1" mark on the Basys 3 (reversed, 3.3 V and GND swap).
- **J2** is the electret input: pin 1 = (+), pin 2 = (−, body). The capsule sits in the stethoscope tube on a short shielded cable.
- Fabricated and assembled by JLCPCB: 2-layer FR-4, 1.6 mm, HASL, 1 oz. ICs: **MCP6002T-I/SN** (C7377), **MCP3201T-CI/SN** (C623230).
