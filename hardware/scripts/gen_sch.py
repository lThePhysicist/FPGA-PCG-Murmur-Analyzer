"""PCG mic board rev 2 - KiCad schematic generator.
Reads KiCad's own symbol libraries, embeds the symbols, and gives every pin a short
wire + net label (or power symbol). The netlist comes from the SAME source as gen_pcb.py
(PARTS); check_design.py compares the schematic netlist with the PCB.
Calistirma: python gen_sch.py
"""
import os, re, uuid, importlib.util

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
KI = os.environ.get('KICAD10_SYMBOL_DIR', '/usr/share/kicad/symbols')
OUT = os.path.join(ROOT, 'FPGA_PCG_Analyzer.kicad_sch')
U = lambda: str(uuid.uuid4())
NS = uuid.UUID('6f1c0a52-5d1e-4f4b-9f7e-3c2a1b0d9e11')
SYMID = lambda ref, unit: str(uuid.uuid5(NS, f'{ref}/{unit}'))   # same as gen_pcb.py

# ---------------- s-expression parser ----------------
def parse(txt):
    tok = re.findall(r'\(|\)|"(?:\\.|[^"\\])*"|[^\s()"]+', txt)
    st = [[]]
    for t in tok:
        if t == '(':
            st.append([])
        elif t == ')':
            x = st.pop(); st[-1].append(x)
        else:
            st[-1].append(t)
    return st[0][0]

def dump(x, ind=0):
    if not isinstance(x, list): return x
    if all(not isinstance(e, list) for e in x) and len(' '.join(x)) < 90:
        return '(' + ' '.join(x) + ')'
    s = '(' + ' '.join(e for e in x[:2] if not isinstance(e, list)) if len(x) > 1 and not isinstance(x[1], list) else '(' + x[0]
    start = 2 if len(x) > 1 and not isinstance(x[1], list) else 1
    for e in x[start:]:
        s += '\n' + '\t' * (ind + 1) + dump(e, ind + 1)
    return s + '\n' + '\t' * ind + ')'

q = lambda s: '"' + s.replace('\\', '\\\\').replace('"', '\\"') + '"'
uq = lambda s: s[1:-1] if s.startswith('"') else s

_libs = {}
def lib(name):
    if name not in _libs:
        _libs[name] = parse(open(os.path.join(KI, name + '.kicad_sym'), encoding='utf-8').read())
    return _libs[name]

def find_sym(libname, sym):
    for e in lib(libname):
        if isinstance(e, list) and e[0] == 'symbol' and uq(e[1]) == sym:
            return e
    raise KeyError(sym)

def flat_symbol(libname, sym):
    """Flatten a derived (extends) symbol and return it as 'Lib:Name'."""
    s = find_sym(libname, sym)
    ext = [e for e in s if isinstance(e, list) and e[0] == 'extends']
    if ext:
        parent = flat_symbol(libname, uq(ext[0][1]))
        pname = uq(parent[1]).split(':', 1)[1]
        props = {uq(e[1]): e for e in s if isinstance(e, list) and e[0] == 'property'}
        out = ['symbol', q(f'{libname}:{sym}')]
        for e in parent[2:]:
            if isinstance(e, list) and e[0] == 'property' and uq(e[1]) in props:
                out.append(props.pop(uq(e[1])))
            elif isinstance(e, list) and e[0] == 'symbol':
                sub = [x for x in e]; sub[1] = q(uq(e[1]).replace(pname, sym, 1)); out.append(sub)
            else:
                out.append(e)
        out.extend(props.values())
        return out
    out = [x for x in s]; out[1] = q(f'{libname}:{sym}')
    return out

def pins_of(symtree, unit):
    """{pin_number: (x, y, angle)} - unit 0 (common) + the requested unit"""
    res = {}
    for e in symtree:
        if isinstance(e, list) and e[0] == 'symbol':
            m = re.match(r'.*_(\d+)_(\d+)$', uq(e[1]))
            if not m or int(m.group(1)) not in (0, unit): continue
            for p in e:
                if isinstance(p, list) and p[0] == 'pin':
                    at = next(a for a in p if isinstance(a, list) and a[0] == 'at')
                    num = next(a for a in p if isinstance(a, list) and a[0] == 'number')
                    res[uq(num[1])] = (float(at[1]), float(at[2]), float(at[3]) if len(at) > 3 else 0.0)
    return res

# ---------------- design (shared with gen_pcb.py) ----------------
spec = importlib.util.spec_from_file_location('gp', os.path.join(ROOT, 'scripts', 'parts_table.py'))
gp = importlib.util.module_from_spec(spec); spec.loader.exec_module(gp)

SYM = {  # symbol by ref prefix
    'R': ('Device', 'R'), 'C': ('Device', 'C'), 'U1': ('Amplifier_Operational', 'MCP6002-xSN'),
    'U2': ('Analog_ADC', 'MCP3201'), 'J1': ('Connector_Generic', 'Conn_01x06'),
    'J2': ('Connector_Generic', 'Conn_01x02'), 'H': ('Mechanical', 'MountingHole'),
}
def symkey(ref):
    return SYM.get(ref) or SYM[ref[0]]

# schematic layout (mm, A3) : ref -> [(unit, x, y, rotation)]
G = 2.54
PLACE = {
  'J2': [(1, 35, 85, 0)], 'R1': [(1, 55, 65, 0)], 'C3': [(1, 72, 85, 90)], 'R7': [(1, 90, 65, 0)],
  'R2': [(1, 40, 175, 0)], 'R3': [(1, 40, 200, 0)], 'C4': [(1, 65, 188, 0)],
  'U1': [(1, 140, 90, 0), (2, 260, 92, 0), (3, 130, 185, 0)],
  'R4': [(1, 120, 120, 0)], 'C5': [(1, 120, 136, 0)], 'R5': [(1, 140, 62, 90)], 'C1': [(1, 155, 185, 0)],
  'R8': [(1, 200, 90, 90)], 'R9': [(1, 232, 90, 90)], 'C7': [(1, 216, 62, 90)], 'C8': [(1, 240, 112, 0)],
  'R6': [(1, 295, 92, 90)], 'C6': [(1, 310, 112, 0)],
  'U2': [(1, 340, 92, 0)], 'C9': [(1, 300, 185, 0)], 'C2': [(1, 320, 185, 0)], 'C10': [(1, 340, 185, 0)],
  'J1': [(1, 390, 92, 0)], 'H1': [(1, 372, 180, 0)], 'H2': [(1, 388, 180, 0)],
}
UNITPINS = {'U1': {1: ['1', '2', '3'], 2: ['5', '6', '7'], 3: ['4', '8']}}

def snap(v): return round(v / 1.27) * 1.27

items, libsyms, used = [], {}, set()
root = str(uuid.uuid5(NS, 'root'))

def text(t, x, y, size=2.0, bold=False):
    items.append(['text', q(t), ['exclude_from_sim', 'no'], ['at', f'{x:.2f}', f'{y:.2f}', '0'],
                  ['effects', ['font', ['size', str(size), str(size)]] + ([['bold', 'yes']] if bold else []), ['justify', 'left']], ['uuid', q(U())]])

def wire(a, b):
    items.append(['wire', ['pts', ['xy', f'{a[0]:.2f}', f'{a[1]:.2f}'], ['xy', f'{b[0]:.2f}', f'{b[1]:.2f}']],
                  ['stroke', ['width', '0'], ['type', 'default']], ['uuid', q(U())]])

pwr_count = [0]
def power(kind, x, y, rot=0):
    key = ('power', kind)
    if key not in libsyms: libsyms[key] = flat_symbol('power', kind)
    pwr_count[0] += 1
    ref = f'#PWR{pwr_count[0]:02d}' if kind != 'PWR_FLAG' else f'#FLG{pwr_count[0]:02d}'
    items.append(['symbol', ['lib_id', q(f'power:{kind}')], ['at', f'{x:.2f}', f'{y:.2f}', str(rot)], ['unit', '1'],
                  ['exclude_from_sim', 'no'], ['in_bom', 'no'], ['on_board', 'yes'], ['dnp', 'no'], ['uuid', q(U())],
                  ['property', q('Reference'), q(ref), ['at', f'{x:.2f}', f'{y+3:.2f}', '0'], ['effects', ['font', ['size', '1.27', '1.27']], ['hide', 'yes']]],
                  ['property', q('Value'), q(kind), ['at', f'{x:.2f}', f'{y-(3 if kind!="GND" else -4):.2f}', '0'], ['effects', ['font', ['size', '1.27', '1.27']]]],
                  ['property', q('Footprint'), q(''), ['at', f'{x:.2f}', f'{y:.2f}', '0'], ['effects', ['font', ['size', '1.27', '1.27']], ['hide', 'yes']]],
                  ['pin', q('1'), ['uuid', q(U())]],
                  ['instances', ['project', q('FPGA_PCG_Analyzer'), ['path', q('/' + root), ['reference', q(ref)], ['unit', '1']]]]])

def label(net, x, y, ang):
    j = 'left' if ang == 0 else ('right' if ang == 180 else 'left')
    items.append(['label', q(net), ['at', f'{x:.2f}', f'{y:.2f}', str(int(ang))],
                  ['effects', ['font', ['size', '1.27', '1.27']], ['justify', j, 'bottom']], ['uuid', q(U())]])

def noconnect(x, y):
    items.append(['no_connect', ['at', f'{x:.2f}', f'{y:.2f}'], ['uuid', q(U())]])

for ref, fp, val, lcsc, px, py, prot, pins in gp.PARTS:
    lk = symkey(ref)
    if lk not in libsyms: libsyms[lk] = flat_symbol(*lk)
    st = libsyms[lk]
    for unit, X, Y, rot in PLACE[ref]:
        X, Y = snap(X), snap(Y)
        allp = pins_of(st, unit)
        mine = UNITPINS.get(ref, {}).get(unit)
        props = [['property', q('Reference'), q(ref), ['at', f'{X+3.5:.2f}', f'{Y-4:.2f}', '0'], ['effects', ['font', ['size', '1.27', '1.27']], ['justify', 'left']]],
                 ['property', q('Value'), q(val), ['at', f'{X+3.5:.2f}', f'{Y+4:.2f}', '0'], ['effects', ['font', ['size', '1.27', '1.27']], ['justify', 'left']]],
                 ['property', q('Footprint'), q(f'{fp[0]}:{fp[1]}'), ['at', f'{X:.2f}', f'{Y:.2f}', '0'], ['effects', ['font', ['size', '1.27', '1.27']], ['hide', 'yes']]],
                 ['property', q('Datasheet'), q(''), ['at', f'{X:.2f}', f'{Y:.2f}', '0'], ['effects', ['font', ['size', '1.27', '1.27']], ['hide', 'yes']]],
                 ['property', q('LCSC'), q(lcsc), ['at', f'{X:.2f}', f'{Y:.2f}', '0'], ['effects', ['font', ['size', '1.27', '1.27']], ['hide', 'yes']]]]
        items.append(['symbol', ['lib_id', q(f'{lk[0]}:{lk[1]}')], ['at', f'{X:.2f}', f'{Y:.2f}', str(rot)], ['unit', str(unit)],
                      ['exclude_from_sim', 'no'], ['in_bom', 'no' if ref.startswith('H') else 'yes'], ['on_board', 'yes'], ['dnp', 'no'],
                      ['uuid', q(SYMID(ref, unit))]] + props + [['pin', q(n), ['uuid', q(U())]] for n in allp] +
                     [['instances', ['project', q('FPGA_PCG_Analyzer'), ['path', q('/' + root), ['reference', q(ref)], ['unit', str(unit)]]]]])
        for n, (lx, ly, ang) in allp.items():
            if mine and n not in mine: continue
            # apply symbol rotation (0/90); library y is up, schematic y is down
            a = (ang + rot) % 360
            if rot == 90: lx, ly = -ly, lx
            x0, y0 = X + lx, Y - ly
            d = {0: (-1, 0), 180: (1, 0), 90: (0, 1), 270: (0, -1)}[int(a)]   # pin outward direction
            L = 2 * G
            if ref == 'J1' and n in ('5', '6'): L = (4 if n == '5' else 2) * G   # J1 power pins apart
            x1, y1 = snap(x0 + d[0] * L), snap(y0 + d[1] * L)
            net = pins.get(n, '')
            if not net:
                noconnect(x0, y0); continue
            wire((x0, y0), (x1, y1))
            if ref == 'J1' and net in ('GND', 'VCC'):
                # J1 pins 5 (GND) and 6 (VCC) are adjacent: GND goes long left then down, VCC short then down
                x2, y2 = x1, y1 + (4 if net == 'GND' else 2) * G
                wire((x1, y1), (x2, y2)); power(net, x2, y2, 0 if net == 'GND' else 180)
                continue
            if net in ('GND', 'VCC'):
                # turn the power symbol away from the pin (GND body down, VCC up)
                if d[0] < 0:   r = 270 if net == 'GND' else 90
                elif d[0] > 0: r = 90 if net == 'GND' else 270
                elif d[1] > 0: r = 0 if net == 'GND' else 180
                else:          r = 180 if net == 'GND' else 0
                power(net, x1, y1, r)
            else:
                label(net, x1, y1, 180 if d[0] < 0 else 0)

# power flags (VCC and GND come from J1): separate group, connected by label
for net, fx in (('VCC', 368.3), ('GND', 386.08)):
    fy = 220.98
    power(net, fx, fy, 0 if net == 'VCC' else 0); wire((fx, fy), (fx + G * 2, fy)); power('PWR_FLAG', fx + G * 2, fy)
text('Power flags: VCC and GND come from J1 (Basys3 3.3 V)', 330, 210, 1.5)

# titles and design notes
for t, x, y in [('A - Electret mic input (DC block, 1.65 V bias)', 25, 45), ('C - U1A gain 1 + R5/R4 = 23', 108, 45),
                ('D - U1B Sallen-Key (fc 603 Hz, Q 0,73)', 190, 45), ('E - RC + MCP3201 ADC', 285, 45), ('F - Basys3 PMOD JB', 368, 45),
                ('B - Virtual ground V_MID = 1.65 V', 25, 160), ('U1 supply', 108, 160), ('Decoupling (close to ICs)', 285, 160),
                ('Mounting holes', 365, 160)]:
    text(t, x, y, 1.8, True)

# ---- notes (text only: symbols, wires and nets unchanged) ----
NOTES = [
  (25, 103, 'NOTE A - Mic input', [
    'J2 pin 1 = electret (+), pin 2 = body/GND.',
    'Stethoscope bell + electret capsule, short shielded cable.',
    'R1 2.2k: load resistor for the JFET inside the capsule (~0.5 mA).',
    'C3 1uF: blocks DC; C3 + R7 = 1.6 Hz high-pass.',
    'R7 100k: biases the U1A input at VMID (1.65 V).',
    'Heart sounds are 20-400 Hz -> C3/R7 do not attenuate them.']),
  (190, 128, 'NOTE D/E - Filter and ADC', [
    'U1B Sallen-Key (unity gain): fc = 1/(2*pi*R*sqrt(C7*C8)) = 603 Hz, Q = 0.73.',
    '400 Hz: -0.8 dB (murmur band kept), above 1 kHz attenuated (no aliasing).',
    'R6 1k + C6 100n: 1.6 kHz RC; C6 supplies charge to the ADC sampling cap.',
    'MCP3201: VREF = VDD = 3.3 V -> 1 LSB = 0.8 mV; IN- = GND (datasheet: VSS +-100 mV).',
    'In silence the ADC code is ~2048 (1.65 V); the FPGA subtracts 2048.']),
  (365, 122, 'NOTE F - PMOD JB connection', [
    'JB1 A14 = CS    JB2 = nc',
    'JB3 B15 = MISO  JB4 B16 = SCK',
    'JB5 = GND       JB6 = 3.3 V',
    'SCK 500 kHz, 2 kHz sampling',
    'If plugged in reversed, 3.3 V / GND',
    'swap: measure JB6 first!']),
  (25, 218, 'NOTE B - Virtual ground', [
    'Single 3.3 V supply: 1.65 V midpoint',
    'so the signal can swing both ways.',
    'C4 10uF filters supply noise.']),
  (108, 205, 'NOTE C - U1A gain', [
    'Non-inverting amp: 1 + R5/R4 = x23 (27 dB).',
    'C5 blocks the DC path -> DC gain 1,',
    'VA stays at 1.65 V, no clipping.',
    'R4 + C5 = 1.6 Hz lower corner.',
    'Heart sound ~10-50 mV -> VA ~0.2-1.2 V peak.']),
  (190, 226, 'Signal flow', [
    'MIC_OUT --C3--> INP --U1A x23--> VA --R8,R9 Sallen-Key--> VB --R6/C6--> ADCIN --MCP3201--> SPI --> Basys3',
    'Net names: VMID 1.65 V midpoint | INN U1A feedback | FB4 between R4-C5 | SKX/SKP Sallen-Key internal nodes',
    '',
    'Assembly: all SMD parts by JLCPCB (top side). J1 (1x6 right-angle) and J2 hand-soldered.',
    'Board draws ~1.5 mA (U1 ~0.2 mA, U2 ~0.4 mA, mic ~0.5 mA) -> Basys3 PMOD 3.3 V is enough.']),
]
for x, y, head, lines in NOTES:
    text(head, x, y, 1.6, True)
    for i, l in enumerate(lines):
        text(l, x, y + 4 + i * 3.2, 1.4)
text('PCG Mic Board rev 2 - FPGA Heart Murmur Analyzer (Basys3)', 25, 20, 3.0, True)
text('Source: scripts/parts_table.py (same netlist as the PCB). Parts JLCPCB/LCSC, basic passives. HPF corners C3-R7 and R4-C5 ~1.6 Hz.', 25, 27, 1.8)
text('Sallen-Key: R8 = R9 = 8.2k, C7 = 47n, C8 = 22n -> 400 Hz: -0.8 dB, 1.6 kHz: -20 dB (incl. RC). Sampling 2 kHz (FPGA).', 25, 31, 1.8)

ver = next(e for e in lib('Device') if isinstance(e, list) and e[0] == 'version')[1]
doc = ['kicad_sch', ['version', ver], ['generator', '"eeschema"'], ['generator_version', '"10.0"'], ['uuid', q(root)], ['paper', '"A3"'],
       ['title_block', ['title', '"PCG Mic Board rev 2"'], ['date', '"2026-11-09"'], ['rev', '"2"'],
        ['company', '"Mert Konyar"'], ['comment', '1', '"FPGA PCG Analyzer - Basys3 PMOD JB"']],
       ['lib_symbols'] + list(libsyms.values())] + items + [['sheet_instances', ['path', '"/"', ['page', '"1"']]], ['embedded_fonts', 'no']]
open(OUT, 'w', encoding='utf-8').write(dump(doc) + '\n')
print('schematic written:', OUT, '| symbols', len(libsyms), '| items', len(items))
