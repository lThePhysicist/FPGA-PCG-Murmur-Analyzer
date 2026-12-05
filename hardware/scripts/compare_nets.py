"""Compare the schematic netlist (kicad-cli sch export netlist) with the PCB table (parts_table.py)
and optionally with the pad nets of the actual .kicad_pcb file.
Kullanim: python compare_nets.py <schematic.net> [pcb_pads.json]"""
import re, sys, json, os, importlib.util
here = os.path.dirname(os.path.abspath(__file__))
sp = importlib.util.spec_from_file_location('pt', os.path.join(here, 'parts_table.py'))
pt = importlib.util.module_from_spec(sp); sp.loader.exec_module(pt)

def groups(d):
    g = {}
    for k, v in d.items(): g.setdefault(v, set()).add(k)
    return sorted(sorted(s) for s in g.values() if len(s) > 1)

txt = open(sys.argv[1], encoding='utf-8').read()
sch = {}
for blk in re.split(r'\n\t\t\(net\n', txt.split('(nets', 1)[1])[1:]:
    name = re.search(r'\(name "([^"]*)"\)', blk).group(1).lstrip('/')
    for r, p in re.findall(r'\(ref "([^"]+)"\)\s*\(pin "([^"]+)"\)', blk):
        if not name.startswith('unconnected'): sch[(r, p)] = name
tab = {(ref, pin): net for ref, _, _, _, _, _, _, pins in pt.PARTS for pin, net in pins.items() if net}
ok = groups(sch) == groups(tab)
print(f'schematic {len(groups(sch))} nets | table {len(groups(tab))} nets | schematic == table: {ok}')
res = {'sch_vs_table': ok}
if len(sys.argv) > 2:
    pcb = {tuple(k.split(':')): v for k, v in json.load(open(sys.argv[2])).items() if v}
    ok2 = groups(pcb) == groups(sch)
    print(f'pcb {len(groups(pcb))} net | sematik == pcb: {ok2}')
    res['sch_vs_pcb'] = ok2
    for a in groups(sch):
        if a not in groups(pcb): print('  FARK:', a)
sys.exit(0 if all(res.values()) else 1)
