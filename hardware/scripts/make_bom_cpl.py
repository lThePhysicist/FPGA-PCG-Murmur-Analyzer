"""BOM and CPL (placement) files for JLCPCB SMT assembly.
  production/jlcpcb_bom.csv  : Comment, Designator, Footprint, LCSC Part #
  production/jlcpcb_cpl.csv  : Designator, Mid X, Mid Y, Layer, Rotation
  production/hand_solder.csv  : JLC'nin dizmeyecegi parcalar (J1 baslik, J2 mikrofon konnektoru)
Coordinates: board bottom-left = (0,0), y up (what JLC expects). Source: the actual .kicad_pcb."""
import os, csv
import pcbnew

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, 'production'); os.makedirs(OUT, exist_ok=True)
b = pcbnew.LoadBoard(os.path.join(ROOT, 'FPGA_PCG_Analyzer.kicad_pcb'))
bb = b.GetBoardEdgesBoundingBox()
# centre of the edge line = Gerber board outline (subtract half the line width)
ew_ = max(pcbnew.ToMM(d.GetWidth()) for d in b.GetDrawings() if d.GetLayer() == pcbnew.Edge_Cuts) / 2
x0, y1 = pcbnew.ToMM(bb.GetLeft()) + ew_, pcbnew.ToMM(bb.GetBottom()) - ew_
HAND = {'J1': '1x6 male pin header, 2.54 mm, right angle (Basys3 PMOD JB)', 'J2': '1x2 male pin header 2.54 mm (electret mic cable)'}

groups, cpl, hand = {}, [], []
for m in sorted(b.GetFootprints(), key=lambda m: m.GetReference()):
    ref = m.GetReference()
    if ref.startswith('H'): continue
    if ref in HAND:
        hand.append([ref, m.GetValue(), HAND[ref]]); continue
    lcsc = m.GetFieldText('LCSC') if m.HasField('LCSC') else ''
    assert lcsc, f'no LCSC code for {ref}'
    fp = m.GetFPID().GetLibItemName().wx_str()
    key = (m.GetValue(), fp, lcsc)
    groups.setdefault(key, []).append(ref)
    p = m.GetPosition()
    cpl.append([ref, f'{pcbnew.ToMM(p.x) - x0:.4f}mm', f'{y1 - pcbnew.ToMM(p.y):.4f}mm', 'Top', f'{m.GetOrientationDegrees() % 360:.0f}'])

with open(os.path.join(OUT, 'jlcpcb_bom.csv'), 'w', newline='', encoding='utf-8') as f:
    w = csv.writer(f); w.writerow(['Comment', 'Designator', 'Footprint', 'LCSC Part #'])
    for (val, fp, lcsc), refs in sorted(groups.items(), key=lambda kv: kv[1][0]):
        w.writerow([val, ','.join(refs), fp, lcsc])
with open(os.path.join(OUT, 'jlcpcb_cpl.csv'), 'w', newline='', encoding='utf-8') as f:
    w = csv.writer(f); w.writerow(['Designator', 'Mid X', 'Mid Y', 'Layer', 'Rotation']); w.writerows(cpl)
with open(os.path.join(OUT, 'hand_solder.csv'), 'w', newline='', encoding='utf-8') as f:
    w = csv.writer(f); w.writerow(['Ref', 'Value', 'Description']); w.writerows(hand)
print(f'BOM {len(groups)} lines, CPL {len(cpl)} parts, hand-soldered {len(hand)}')
