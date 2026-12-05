"""Pre-production design checks (runs with KiCad's python).
KiCad DRC (check/drc.json) + extra rules. Writes check/report.txt, exit code 1 on failure."""
import os, re, json, math, importlib.util
import pcbnew

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
b = pcbnew.LoadBoard(os.path.join(ROOT, 'FPGA_PCG_Analyzer.kicad_pcb'))
OX, OY = 100.0, 100.0
mm = pcbnew.ToMM
lines, fails = [], []
def ok(cond, msg):
    lines.append(('PASS   ' if cond else 'FAIL   ') + msg)
    if not cond: fails.append(msg)

# 1) KiCad DRC + schematic parity
d = json.load(open(os.path.join(ROOT, 'check', 'drc.json'), encoding='utf-8'))
viol = [v for v in d['violations'] if not (v['type'] == 'silk_edge_clearance' and any("J1" in i['description'] for i in v['items']))]
ok(len(viol) == 0, f'KiCad DRC: {len(viol)} violations (ignoring J1 silkscreen over the edge; the header overhangs by design)')
for v in viol[:10]: lines.append('         - ' + v['type'] + ': ' + '; '.join(i['description'] for i in v['items']))
ok(len(d.get('unconnected_items', [])) == 0, f"Unconnected items: {len(d.get('unconnected_items', []))}")
ok(len(d.get('schematic_parity', [])) == 0, f"Schematic-PCB parity: {len(d.get('schematic_parity', []))} differences")

# 2) pad nets == schematic netlist
sch = {}
txt = open(os.path.join(ROOT, 'check', 'schematic.net'), encoding='utf-8').read()
for blk in re.split(r'\n\t\t\(net\n', txt.split('(nets', 1)[1])[1:]:
    name = re.search(r'\(name "([^"]*)"\)', blk).group(1)
    for r, p in re.findall(r'\(ref "([^"]+)"\)\s*\(pin "([^"]+)"\)', blk):
        if not name.startswith('unconnected'): sch[(r, p)] = name
pcb = {}
for m in b.GetFootprints():
    for p in m.Pads():
        if p.GetNetname() and not p.GetNetname().startswith('unconnected'):
            pcb[(m.GetReference(), p.GetNumber())] = p.GetNetname()
ok(sch == pcb, f'Pad nets match the schematic ({len(pcb)} pads)')

# 3) track widths
tr = [t for t in b.GetTracks() if t.GetClass() == 'PCB_TRACK']
vias = [t for t in b.GetTracks() if t.GetClass() == 'PCB_VIA']
pw = [t for t in tr if t.GetNetname() in ('VCC', 'GND')]
ok(all(mm(t.GetWidth()) >= 0.499 for t in pw), f'Power tracks >= 0.5 mm ({len(pw)} tracks; thinnest {min([mm(t.GetWidth()) for t in pw] or [0]):.2f} mm)')
sig = [t for t in tr if t.GetNetname() not in ('VCC', 'GND')]
ok(all(mm(t.GetWidth()) >= 0.299 for t in sig), f'Signal tracks >= 0.3 mm ({len(sig)} tracks)')
ok(all(mm(v.GetDrill()) >= 0.3 and mm(v.GetWidth(pcbnew.F_Cu)) - mm(v.GetDrill()) >= 0.3 for v in vias),
   f'Via: drill >= 0.3 mm, ring >= 0.15 mm ({len(vias)} vias) [JLCPCB min 0.2 / 0.13]')

# 4) acute angles (< 90 deg) - track ends meeting on the same layer and net
def ends(t): return [(round(mm(t.GetStart().x), 3), round(mm(t.GetStart().y), 3)), (round(mm(t.GetEnd().x), 3), round(mm(t.GetEnd().y), 3))]
acute = 0
idx = {}
for t in tr:
    for e in ends(t): idx.setdefault((t.GetLayer(), t.GetNetname(), e), []).append(t)
for (layer, net, e), ts in idx.items():
    if len(ts) != 2: continue
    vs = []
    for t in ts:
        a, c = ends(t); o = c if a == e else a
        vs.append((o[0] - e[0], o[1] - e[1]))
    n1, n2 = math.hypot(*vs[0]), math.hypot(*vs[1])
    if n1 < 1e-6 or n2 < 1e-6: continue
    ang = math.degrees(math.acos(max(-1, min(1, (vs[0][0]*vs[1][0] + vs[0][1]*vs[1][1]) / (n1*n2)))))
    if ang < 89.0: acute += 1
ok(acute == 0, f'Acute (< 90 deg) track corners: {acute}')

# 5) decoupling distances
def pad(ref, num):
    m = b.FindFootprintByReference(ref); p = m.FindPadByNumber(num); q = p.GetPosition(); return mm(q.x), mm(q.y)
def dist(a, c): return math.hypot(a[0] - c[0], a[1] - c[1])
for cref, cpin, uref, upin, lim in [('C1', '1', 'U1', '8', 4.0), ('C2', '1', 'U2', '8', 4.0), ('C9', '1', 'U2', '1', 5.0)]:
    dd = dist(pad(cref, cpin), pad(uref, upin))
    ok(dd <= lim, f'{cref} -> {uref} pin {upin} distance {dd:.1f} mm (<= {lim} mm)')

# 6) analog/digital separation: SPI tracks stay right of U2 (x >= U2 centre)
u2x = mm(b.FindFootprintByReference('U2').GetPosition().x)
spi = [t for t in tr if t.GetNetname() in ('/CS', '/MISO', '/SCK')]
ok(all(min(mm(t.GetStart().x), mm(t.GetEnd().x)) >= u2x - 4.0 for t in spi), f'SPI tracks ({len(spi)}) stay out of the analog area (right of U2 left pins)')
ain = [t for t in tr if t.GetNetname() in ('/INP', '/MIC_OUT')]
ok(all(math.hypot(mm(t.GetEnd().x - t.GetStart().x), mm(t.GetEnd().y - t.GetStart().y)) < 15 for t in ain), 'High-impedance input traces (MIC_OUT, INP) short (< 15 mm segments)')

# 7) GND pour
zs = [z for z in b.Zones() if z.GetNetname() == 'GND']
ok(len(zs) == 2 and all(z.IsFilled() and z.GetFilledArea() > 0 for z in zs), f'GND pour filled on both layers ({len(zs)} zones)')
for z in zs:
    lines.append(f'         {b.GetLayerName(z.GetLayer())}: {z.GetFilledArea() / 1e12:.0f} mm2')

# 8) board and parts inside the outline
bb = b.GetBoardEdgesBoundingBox()
W, H = mm(bb.GetWidth()), mm(bb.GetHeight())
def _icinde(m):
    g = m.GetBoundingBox(False)   # keep the temp box alive: GetOrigin() returns a reference (dangling in SWIG otherwise)
    o, e = pcbnew.VECTOR2I(g.GetOrigin()), pcbnew.VECTOR2I(g.GetEnd())
    return bb.Contains(o) and bb.Contains(e)
inside = all(m.GetReference() == 'J1' or _icinde(m) for m in b.GetFootprints())
ok(inside, f'All parts except J1 inside the board ({W:.1f} x {H:.1f} mm)')
j1 = b.FindFootprintByReference('J1').GetBoundingBox(False)
ok(mm(j1.GetRight()) - OX > W + 3, f'J1 pins overhang the edge by {mm(j1.GetRight()) - OX - W:.1f} mm (plugs into the Basys3 PMOD)')

rep = '\n'.join(['PCG mic board - pre-production check report', '=' * 52] + lines +
                ['', f'RESULT: {"ALL CHECKS PASSED" if not fails else str(len(fails)) + " FAILED"}',
                 f'Tracks {len(tr)}, vias {len(vias)}, parts {len(list(b.GetFootprints()))}'])
open(os.path.join(ROOT, 'check', 'report.txt'), 'w', encoding='utf-8').write(rep + '\n')
print(rep)
raise SystemExit(1 if fails else 0)
