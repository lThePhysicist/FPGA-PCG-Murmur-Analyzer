"""results/improvements.json -> comparison chart. python3 scripts/plot_improvements.py <json> <png>"""
import json, sys
import matplotlib; matplotlib.use('Agg')
import matplotlib.pyplot as plt
import numpy as np
R = json.load(open(sys.argv[1]))['res']
keys = ['A', 'C', 'E', 'F']
lab = {'A': 'A · baseline', 'C': 'C · cost +\nthreshold shift', 'E': 'E · decide on\npoor segmentation', 'F': 'F · C + E'}
M = [('sens', 'Sensitivity', '#2a78d6'), ('weak', 'Weak murmur detection', '#eb6834'), ('bacc', 'Balanced accuracy', '#1baf7a')]
fig, ax = plt.subplots(figsize=(10, 4.6), dpi=160)
x = np.arange(len(keys)); w = 0.26
for j, (k, name, c) in enumerate(M):
    v = [100 * R[q][k] for q in keys]
    b = ax.bar(x + (j - 1) * (w + 0.015), v, w, color=c, label=name, edgecolor='white', linewidth=2)
    for xi, vi in zip(x + (j - 1) * (w + 0.015), v):
        ax.text(xi, vi + 0.8, f'{vi:.1f}%', ha='center', fontsize=9, color='#1E1A22')
ax.set_xticks(x); ax.set_xticklabels([lab[k] for k in keys], fontsize=10)
ax.set_ylim(0, 78); ax.set_ylabel('% (10 repeats × 5 folds, patient-wise)', fontsize=9, color='#5B5560')
ax.grid(axis='y', alpha=0.25); ax.set_axisbelow(True); ax.spines[['top', 'right']].set_visible(False)
ax.legend(frameon=False, ncol=3, loc='upper left', fontsize=9.5)
plt.tight_layout(); plt.savefig(sys.argv[2]); print(sys.argv[2])
