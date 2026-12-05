"""Plot a Vivado XSim VCD and overlay the MATLAB golden values.
Usage: python scripts/plot_vcd.py <wave.vcd> <sim_data/record> <out.png>"""
import sys, re
import matplotlib
matplotlib.use('Agg')
import matplotlib.pyplot as plt

vcd, rec, out = sys.argv[1], sys.argv[2], sys.argv[3]
ids, vals, wid, t = {}, {}, {}, 0
for line in open(vcd, encoding='utf-8', errors='replace'):
    line = line.strip()
    if line.startswith('$var'):
        p = line.split(); ids[p[3]] = p[4]; vals[p[4]] = []; wid[p[4]] = int(p[2])
    elif line.startswith('#'):
        t = int(line[1:])
    elif line[:1] in 'bB' and len(line[1:].split()) == 2:
        v, i = line[1:].split()
        if i in ids and 'x' not in v and 'z' not in v:
            vals[ids[i]].append((t, int(v, 2), wid[ids[i]]))
    elif line[:1] in '01' and len(line) > 1 and line[1:] in ids:
        vals[ids[line[1:]]].append((t, int(line[0]), 1))

def signed(v, n): return v - (1 << n) if v >> (n - 1) else v
def strobe(data, valid):
    """data values where valid=1 (one per valid sample)"""
    vt = [tt for tt, v, _ in vals[valid] if v == 1]
    d = vals[data]; out_, j, cur = [], 0, None
    for tt in vt:
        while j < len(d) and d[j][0] <= tt: cur = d[j]; j += 1
        out_.append(cur)
    return out_

fs = [signed(v, n) for _, v, n in strobe('fir_s', 'fir_valid')]
es = [v for _, v, _ in strobe('env_s', 'env_valid')]
em = [v for _, v, _ in strobe('env_m', 'env_valid')]
ev = [(v, n) for (_, v, n) in strobe('ev_idx', 'ev_valid')]
ty = [v for _, v, _ in strobe('ev_typ', 'ev_valid')]
ea = [v for _, v, _ in strobe('ev_a', 'ev_valid')]
eb = [v for _, v, _ in strobe('ev_b', 'ev_valid')]
gold_es = [int(x) for x in open(rec + '/env_s.txt')]
gold_fs = [int(x) for x in open(rec + '/fir_s.txt')]
fin = open(rec + '/final.txt').read().split()
fs_hz = 2000
tt = [i / fs_hz for i in range(len(es))]

fig, ax = plt.subplots(4, 1, figsize=(13, 9), sharex=True)
ax[0].plot([i / fs_hz for i in range(len(fs))], fs, color='0.35', lw=0.6, label='Vivado fir_s')
ax[0].plot([i / fs_hz for i in range(len(gold_fs))], gold_fs, 'r:', lw=0.6, label='MATLAB pcg_chain')
ax[0].set_title('S1/S2 band FIR output (20–100 Hz)'); ax[0].legend(loc='upper right')
ax[1].plot(tt, es, 'b', lw=0.9, label='Vivado env_s'); ax[1].plot(tt, gold_es[:len(tt)], 'r:', lw=0.9, label='MATLAB')
for (idx, _), typ, a, b in zip(ev, ty, ea, eb):
    ax[1].plot(idx / fs_hz, es[idx - 1] if idx - 1 < len(es) else 0, 'kv')
    if typ:
        for k in (1, 2, 3):
            ax[k].axvspan(a / fs_hz, b / fs_hz, color=('#f6c6c6' if typ == 1 else '#c9d8f6'), alpha=0.6, lw=0)
ax[1].set_title('S1/S2 envelope + detected peaks (▼); red = systole, blue = diastole window'); ax[1].legend(loc='upper right')
ax[2].plot(tt, em, color='#C0561C', lw=0.9); ax[2].set_title('Murmur band envelope (100–400 Hz)')
d = [abs(a - b) for a, b in zip(es, gold_es)]
ax[3].plot(tt, d[:len(tt)], 'g'); ax[3].set_ylim(-0.5, 1.5)
ax[3].set_title(f'|Vivado − MATLAB| envelope difference (max {max(d)})  ·  decision: EsE={fin[1]} EdE={fin[2]} → '
                f'{"MURMUR" if fin[8] == "1" else "NORMAL"}')
ax[3].set_xlabel('Time (s)')
for a_ in ax: a_.grid(alpha=0.3)
fig.suptitle(f'Vivado XSim (tb_pcg_core) – {rec.split("/")[-1]}: compared with the MATLAB golden model', fontsize=13)
fig.tight_layout(); fig.savefig(out, dpi=130)
print(f'FIR samples {len(fs)}, env samples {len(es)}, events {len(ev)}, max env diff {max(d)}, max FIR diff {max(abs(a-b) for a,b in zip(fs, gold_fs))}')
