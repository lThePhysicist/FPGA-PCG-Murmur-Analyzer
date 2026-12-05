"""results/stages.json -> stage comparison chart. python3 scripts/plot_stages.py <json> <png>"""
import json, sys
import matplotlib; matplotlib.use('Agg')
import matplotlib.pyplot as plt
import numpy as np
S = json.load(open(sys.argv[1]))['stages']
M = [(1, 'Sensitivity', '#2a78d6'), (4, 'Weak murmur detection', '#eb6834'), (3, 'Balanced accuracy', '#1baf7a'), (2, 'Specificity', '#eda100')]
fig, ax = plt.subplots(figsize=(10, 4.8), dpi=160)
x = np.arange(len(S)); w = 0.2
for j, (k, name, c) in enumerate(M):
    xs = x + (j - 1.5) * (w + 0.012); v = [100 * s[k] for s in S]
    ax.bar(xs, v, w, color=c, label=name, edgecolor='white', linewidth=2)
    for xi, vi in zip(xs, v):
        ax.text(xi, vi + 1, f'{vi:.1f}%', ha='center', fontsize=8.5, color='#1E1A22')
ax.set_xticks(x); ax.set_xticklabels([s[0] for s in S], fontsize=10)
ax.set_ylim(0, 92); ax.set_ylabel('% · MATLAB, patient-wise nested CV (10 × 5 folds)', fontsize=9, color='#5B5560')
ax.grid(axis='y', alpha=0.25); ax.set_axisbelow(True); ax.spines[['top', 'right']].set_visible(False)
ax.legend(frameon=False, ncol=4, loc='upper left', fontsize=9.5)
plt.tight_layout(); plt.savefig(sys.argv[2]); print(sys.argv[2])
