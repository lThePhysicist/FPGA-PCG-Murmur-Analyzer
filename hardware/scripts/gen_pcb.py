"""PCG mic board rev 2 - KiCad PCB generator (KiCad 10 pcbnew Python API).
Run: "<KiCad>\\bin\\python.exe" gen_pcb.py [place|import_ses|finish]
  place      : place parts, assign nets, set rules, export DSN
  import_ses : import the Freerouting SES file
  finish     : GND dokum alanlari + doldurma + kaydet
Part values / LCSC codes: BOM table below (JLCPCB basic parts preferred).
"""
import os, sys, json, uuid
import pcbnew

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
LIB = os.path.join(os.path.dirname(os.path.dirname(sys.executable)), 'share', 'kicad', 'footprints')
PCB = os.path.join(ROOT, 'FPGA_PCG_Analyzer.kicad_pcb')
DSN = os.path.join(ROOT, 'routing', 'FPGA_PCG_Analyzer.dsn')
SES = os.path.join(ROOT, 'routing', 'FPGA_PCG_Analyzer.ses')
W, H = 52.0, 32.0          # board size (mm)
OX, OY = 100.0, 100.0      # page offset
mm = lambda v: pcbnew.FromMM(v)
NS = uuid.UUID('6f1c0a52-5d1e-4f4b-9f7e-3c2a1b0d9e11')   # same as gen_sch.py
NETNAME = lambda n: n if n in ('GND', 'VCC') else '/' + n      # schematic net names
pt = lambda x, y: pcbnew.VECTOR2I(mm(OX + x), mm(OY + y))

import importlib.util as _iu
_sp = _iu.spec_from_file_location('parts_table', os.path.join(os.path.dirname(os.path.abspath(__file__)), 'parts_table.py'))
_pt = _iu.module_from_spec(_sp); _sp.loader.exec_module(_pt)
PARTS = _pt.PARTS

REFPOS = {'U1': (0, -3.6), 'U2': (0, -3.6), 'J1': (-1.0, -2.0), 'J2': (0, -2.0), 'H1': (0, 0), 'H2': (0, 0),
          'R8': (1.9, 0), 'R1': (-1.9, 0), 'R7': (1.9, 0), 'C7': (1.6, 0), 'R6': (-1.9, 0), 'C6': (-1.9, 0), 'R2': (-1.9, 0), 'R3': (0, -2.7), 'C4': (1.9, 0), 'C8': (1.9, 0), 'R4': (-1.9, 0), 'C5': (-1.9, 0), 'R9': (-1.9, 0)}

def load(lib, name):
    m = pcbnew.FootprintLoad(os.path.join(LIB, lib + '.pretty'), name)
    assert m is not None, f'footprint not found: {lib}:{name}'
    return m

def place():
    b = pcbnew.BOARD()
    ds = b.GetDesignSettings()
    ds.SetCopperLayerCount(2)
    # JLCPCB standard 2-layer: track/space >= 0.127 mm, via 0.3/0.6 mm -> values with margin
    ds.m_TrackMinWidth = mm(0.2); ds.m_MinClearance = mm(0.2)
    ds.m_ViasMinSize = mm(0.6); ds.m_MinThroughDrill = mm(0.3); ds.m_HoleClearance = mm(0.25)
    ds.m_CopperEdgeClearance = mm(0.4)
    nc = ds.m_NetSettings.GetDefaultNetclass()
    nc.SetTrackWidth(mm(0.3)); nc.SetClearance(mm(0.3)); nc.SetViaDiameter(mm(0.7)); nc.SetViaDrill(mm(0.35))
    pwr = pcbnew.NETCLASS('POWER')
    pwr.SetTrackWidth(mm(0.5)); pwr.SetClearance(mm(0.3)); pwr.SetViaDiameter(mm(0.8)); pwr.SetViaDrill(mm(0.4))
    ds.m_NetSettings.SetNetclass('POWER', pwr)
    # edge
    r = pcbnew.PCB_SHAPE(b, pcbnew.SHAPE_T_RECT)
    r.SetStart(pt(0, 0)); r.SetEnd(pt(W, H)); r.SetLayer(pcbnew.Edge_Cuts); r.SetWidth(mm(0.1))
    b.Add(r)
    # keep-out strip along the edge (Freerouting reads it from the DSN) for edge clearance
    K = 0.8
    for (x1, y1, x2, y2) in [(0, 0, W, K), (0, H - K, W, H), (0, 0, K, H), (W - K, 0, W, H)]:
        ka = pcbnew.ZONE(b); ka.SetIsRuleArea(True); ka.SetLayerSet(pcbnew.LSET.AllCuMask())
        ka.SetDoNotAllowTracks(True); ka.SetDoNotAllowVias(True); ka.SetDoNotAllowZoneFills(False)
        ka.SetDoNotAllowPads(False); ka.SetDoNotAllowFootprints(False)
        o = ka.Outline(); o.NewOutline()
        for x, y in [(x1, y1), (x2, y1), (x2, y2), (x1, y2)]: o.Append(mm(OX + x), mm(OY + y))
        b.Add(ka)
    nets = {}
    def net(n):
        if n not in nets:
            ni = pcbnew.NETINFO_ITEM(b, n); b.Add(ni); nets[n] = ni
        return nets[n]
    for ref, (lib, name), val, lcsc, x, y, rot, pins in PARTS:
        m = load(lib, name)
        m.SetReference(ref); m.SetValue(val)
        m.SetFPID(pcbnew.LIB_ID(lib, name))
        if not ref.startswith('H') or True:
            m.SetPath(pcbnew.KIID_PATH('/' + str(uuid.uuid5(NS, f'{ref}/1'))))
        m.SetPosition(pt(x, y)); m.SetOrientationDegrees(rot)
        rf = m.Reference(); vf = m.Value()
        vf.SetVisible(False)                                   # value only on F.Fab/BOM
        rf.SetTextSize(pcbnew.VECTOR2I(mm(0.8), mm(0.8))); rf.SetTextThickness(mm(0.12))
        dx, dy = REFPOS.get(ref, (1.9, 0) if rot == 90 else (0, -1.6))
        rf.SetPosition(pt(x + dx, y + dy)); rf.SetTextAngleDegrees(0)
        if ref.startswith('H'): rf.SetVisible(False)
        if True:
            m.SetField('LCSC', lcsc)
            fl = m.GetField('LCSC')
            if fl: fl.SetVisible(False)
        b.Add(m)
        for p in m.Pads():
            n = pins.get(p.GetNumber(), None)
            if n: p.SetNet(net(NETNAME(n)))
            elif ref == 'J1' and p.GetNumber() == '2': p.SetNet(net('unconnected-(J1-Pin_2-Pad2)'))
    for n in ('VCC', 'GND'): ds.m_NetSettings.SetNetclassPatternAssignment(n, 'POWER')
    # silkscreen
    for txt, x, y, sz in [('PCG MIC v2.0', 26, 2.6, 1.2), ('BASYS3 PMOD JB', 33.0, 30.4, 0.9), ('MIC', 4.0, 20.6, 0.9)]:
        t = pcbnew.PCB_TEXT(b); t.SetText(txt); t.SetPosition(pt(x, y)); t.SetLayer(pcbnew.F_SilkS)
        t.SetTextSize(pcbnew.VECTOR2I(mm(sz), mm(sz))); t.SetTextThickness(mm(sz * 0.15)); b.Add(t)
    t = pcbnew.PCB_TEXT(b); t.SetText('M. Konyar · 2026'); t.SetPosition(pt(30, 29.5))
    t.SetLayer(pcbnew.B_SilkS); t.SetMirrored(True); t.SetTextSize(pcbnew.VECTOR2I(mm(1.0), mm(1.0))); t.SetTextThickness(mm(0.15)); b.Add(t)
    b.BuildConnectivity()
    pcbnew.SaveBoard(PCB, b)
    os.makedirs(os.path.dirname(DSN), exist_ok=True)
    b = pcbnew.LoadBoard(PCB)
    ok = pcbnew.ExportSpecctraDSN(b, DSN)
    # J1 geometry report (edge overhang check)
    for m in b.GetFootprints():
        if m.GetReference() == 'J1':
            bb = m.GetBoundingBox(False)
            print('J1 bbox x: %.2f .. %.2f mm (board edge %.1f)' % (pcbnew.ToMM(bb.GetLeft()) - OX, pcbnew.ToMM(bb.GetRight()) - OX, W))
    print('placement done, DSN:', ok, DSN)

def import_ses():
    b = pcbnew.LoadBoard(PCB)
    assert pcbnew.ImportSpecctraSES(b, SES), 'SES import failed'
    # Freerouting can neck tracks down at pins: restore every track to its net class width
    # (clearance violations are caught by KiCad DRC; check_design.py verifies)
    for t in b.GetTracks():
        if t.GetClass() == 'PCB_TRACK':
            t.SetWidth(mm(0.5) if t.GetNetname() in ('VCC', 'GND') else mm(0.3))
    pcbnew.SaveBoard(PCB, b)
    print('routes imported:', len(b.GetTracks()), 'tracks/vias')

def finish():
    b = pcbnew.LoadBoard(PCB)
    gnd = b.FindNet('GND')
    for z in [z for z in b.Zones() if not z.GetIsRuleArea()]: b.Remove(z)
    for layer in (pcbnew.F_Cu, pcbnew.B_Cu):
        z = pcbnew.ZONE(b)
        z.SetLayer(layer); z.SetNet(gnd); z.SetIsRuleArea(False)
        z.SetLocalClearance(mm(0.3)); z.SetMinThickness(mm(0.25))
        z.SetPadConnection(pcbnew.ZONE_CONNECTION_THERMAL)
        z.SetThermalReliefGap(mm(0.3)); z.SetThermalReliefSpokeWidth(mm(0.4))
        o = z.Outline(); o.NewOutline()
        for x, y in [(0.3, 0.3), (W - 0.3, 0.3), (W - 0.3, H - 0.3), (0.3, H - 0.3)]:
            o.Append(mm(OX + x), mm(OY + y))
        z.SetAssignedPriority(0)
        b.Add(z)
    pcbnew.ZONE_FILLER(b).Fill(b.Zones())
    # stitching vias: 4 mm grid, >= 0.3 mm from any copper + via radius
    import math
    VD, VH, CL = 0.6, 0.3, 0.35
    segs = [(pcbnew.ToMM(t.GetStart().x), pcbnew.ToMM(t.GetStart().y), pcbnew.ToMM(t.GetEnd().x), pcbnew.ToMM(t.GetEnd().y),
             pcbnew.ToMM(t.GetWidth(pcbnew.F_Cu) if t.GetClass() == 'PCB_VIA' else t.GetWidth()) / 2, t.GetNetname()) for t in b.GetTracks()]
    pads = []
    for m in b.GetFootprints():
        for p in m.Pads():
            bb = p.GetBoundingBox()
            pads.append((pcbnew.ToMM(bb.GetLeft()), pcbnew.ToMM(bb.GetTop()), pcbnew.ToMM(bb.GetRight()), pcbnew.ToMM(bb.GetBottom())))
        if m.GetReference().startswith('H'):
            q = m.GetPosition(); pads.append((pcbnew.ToMM(q.x) - 3.6, pcbnew.ToMM(q.y) - 3.6, pcbnew.ToMM(q.x) + 3.6, pcbnew.ToMM(q.y) + 3.6))
    def seg_d(px, py, x1, y1, x2, y2):
        dx, dy = x2 - x1, y2 - y1; L = dx * dx + dy * dy
        t = 0 if L == 0 else max(0, min(1, ((px - x1) * dx + (py - y1) * dy) / L))
        return math.hypot(px - x1 - t * dx, py - y1 - t * dy)
    added = 0
    for gx in [x * 4.0 + 2.0 for x in range(int(W // 4))]:
        for gy in [y * 4.0 + 2.0 for y in range(int(H // 4))]:
            if gx > W - 2.0 or gy > H - 2.0: continue
            px, py = OX + gx, OY + gy
            r = VD / 2 + CL
            if any(seg_d(px, py, *s_[:4]) < r + s_[4] for s_ in segs): continue
            if any(x1 - r < px < x2 + r and y1 - r < py < y2 + r for x1, y1, x2, y2 in pads): continue
            v = pcbnew.PCB_VIA(b); v.SetPosition(pt(gx, gy)); v.SetWidth(mm(VD)); v.SetDrill(mm(VH)); v.SetNet(gnd)
            b.Add(v); added += 1
            segs.append((px, py, px, py, VD / 2, 'GND'))
    pcbnew.ZONE_FILLER(b).Fill(b.Zones())
    pcbnew.SaveBoard(PCB, b)
    print('GND pour done, stitching vias:', added)

def bom():
    print(json.dumps([(p[0], p[2], p[3]) for p in PARTS], ensure_ascii=False))

if __name__ == '__main__':
    {'place': place, 'import_ses': import_ses, 'finish': finish, 'bom': bom}[sys.argv[1] if len(sys.argv) > 1 else 'place']()
